import Foundation

struct ForgePlannerSceneDTO: Codable, Sendable {
    var id: String
    var purpose: String
    var startSeconds: Double
    var durationSeconds: Double
    var location: String?
    var characters: [String]
    var visualProgression: String
}

struct ForgePlannerShotDTO: Codable, Sendable {
    var id: String
    var sceneID: String?
    var startSeconds: Double
    var durationSeconds: Double
    var prompt: String
    var visualDescription: String
    var camera: String?
    var speaker: String?
    var notes: String?
}

struct ForgePlannerPlanDTO: Codable, Sendable {
    var treatment: String
    var scenes: [ForgePlannerSceneDTO]
    var shots: [ForgePlannerShotDTO]
}

enum ForgePromptCompiler {
    static func compile(shot: ForgeShot, descriptor: ForgeModelDescriptor) -> String {
        var parts: [String] = []
        if !shot.visualDescription.isEmpty { parts.append(shot.visualDescription) }
        if !shot.prompt.isEmpty { parts.append(shot.prompt) }
        if let camera = shot.cameraInstruction, !camera.isEmpty { parts.append(camera) }
        if let location = shot.continuity.location, !location.isEmpty {
            parts.append("Location: \(location)")
        }
        switch descriptor.family {
        case .ltx:
            parts.append("Cinematic continuity, natural motion, temporally stable lighting.")
        case .h3:
            parts.append("Multimodal scene, preserve identity and native audiovisual sync.")
        default:
            break
        }
        return parts.joined(separator: "\n")
    }
}

enum ForgeContinuityValidator {
    static func validate(project: ForgeProject) -> [String] {
        var issues: [String] = []
        let shots = project.auteur.shots.sorted { $0.order < $1.order }
        let ids = shots.map(\.id)
        if Set(ids).count != ids.count {
            issues.append("Duplicate shot IDs")
        }
        var cursor: Double = 0
        for shot in shots {
            if shot.timelineRange.duration.seconds <= 0 {
                issues.append("Shot \(shot.order) has non-positive duration")
            }
            if shot.timelineRange.start.seconds + 0.001 < cursor && !shot.locked {
                issues.append("Shot \(shot.order) overlaps previous shot")
            }
            cursor = max(cursor, shot.timelineRange.end.seconds)
            if let audio = shot.sourceAudioRange, let soundtrack = project.assets.first(where: { $0.id == project.timeline.soundtrackAssetID }) {
                if let duration = soundtrack.duration, audio.end.seconds - 0.05 > duration.seconds {
                    issues.append("Shot \(shot.order) source audio exceeds soundtrack")
                }
                if audio.start.seconds < -0.01 {
                    issues.append("Shot \(shot.order) source audio starts before zero")
                }
            }
            if let modelID = shot.modelID {
                let registry = ForgeModelRegistry(includeDemo: ForgeRuntimeFlags.allowDemoProviders)
                if let descriptor = registry.descriptor(id: modelID), !descriptor.supports(.textToVideo) && !descriptor.supports(.imageToVideo) {
                    issues.append("Shot \(shot.order) model does not support video generation")
                }
            }
        }
        if cursor - 0.25 > project.auteur.targetDuration.seconds {
            issues.append("Shot durations exceed project duration")
        }
        return issues
    }
}

enum ForgeAuteurPlanner {
    static func parsePlan(from raw: String) throws -> ForgePlannerPlanDTO {
        let candidate = extractJSON(from: raw)
        guard let data = candidate.data(using: .utf8) else {
            throw ForgeError.malformedPlannerOutput("Empty planner output")
        }
        do {
            return try JSONDecoder().decode(ForgePlannerPlanDTO.self, from: data)
        } catch {
            throw ForgeError.malformedPlannerOutput(error.localizedDescription)
        }
    }

    static func extractJSON(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}") {
            return String(trimmed[start...end])
        }
        return trimmed
    }

    static func validate(_ dto: ForgePlannerPlanDTO, project: ForgeProject) throws -> ForgePlannerPlanDTO {
        var scenes = dto.scenes
        var shots = dto.shots
        if scenes.isEmpty && shots.isEmpty {
            throw ForgeError.malformedPlannerOutput("Plan has no scenes or shots")
        }
        var seenScene = Set<String>()
        for scene in scenes {
            if !seenScene.insert(scene.id).inserted {
                throw ForgeError.malformedPlannerOutput("Duplicate scene ID \(scene.id)")
            }
            if scene.durationSeconds <= 0 {
                throw ForgeError.malformedPlannerOutput("Scene \(scene.id) duration is invalid")
            }
        }
        var seenShot = Set<String>()
        for shot in shots {
            if !seenShot.insert(shot.id).inserted {
                throw ForgeError.malformedPlannerOutput("Duplicate shot ID \(shot.id)")
            }
            if shot.durationSeconds <= 0 {
                throw ForgeError.malformedPlannerOutput("Shot \(shot.id) duration is invalid")
            }
            if shot.startSeconds < -0.01 {
                throw ForgeError.malformedPlannerOutput("Shot \(shot.id) starts before zero")
            }
            let end = shot.startSeconds + shot.durationSeconds
            if let soundtrack = project.assets.first(where: { $0.id == project.timeline.soundtrackAssetID })?.duration {
                if end - 0.05 > soundtrack.seconds {
                    throw ForgeError.malformedPlannerOutput("Shot \(shot.id) exceeds soundtrack")
                }
            }
        }
        if scenes.isEmpty {
            scenes = shots.map {
                ForgePlannerSceneDTO(
                    id: $0.sceneID ?? $0.id,
                    purpose: $0.visualDescription,
                    startSeconds: $0.startSeconds,
                    durationSeconds: $0.durationSeconds,
                    location: nil,
                    characters: [],
                    visualProgression: $0.visualDescription
                )
            }
        }
        return ForgePlannerPlanDTO(treatment: dto.treatment, scenes: scenes, shots: shots)
    }

    static func apply(_ dto: ForgePlannerPlanDTO, to project: inout ForgeProject, preserveLocked: Bool) {
        project.auteur.treatment = dto.treatment
        let locked = preserveLocked ? Dictionary(uniqueKeysWithValues: project.auteur.shots.filter(\.locked).map { ($0.order, $0) }) : [:]
        project.auteur.scenes = dto.scenes.map { scene in
            ForgeScene(
                purpose: scene.purpose,
                duration: ForgeTimeRange(
                    start: ForgeRationalTime(seconds: scene.startSeconds),
                    duration: ForgeRationalTime(seconds: scene.durationSeconds)
                ),
                location: scene.location,
                characterNames: scene.characters,
                visualProgression: scene.visualProgression,
                audioRange: ForgeTimeRange(
                    start: ForgeRationalTime(seconds: scene.startSeconds),
                    duration: ForgeRationalTime(seconds: scene.durationSeconds)
                )
            )
        }
        var nextShots: [ForgeShot] = []
        for (index, shot) in dto.shots.enumerated() {
            if let existing = locked[index + 1] {
                nextShots.append(existing)
                continue
            }
            let range = ForgeTimeRange(
                start: ForgeRationalTime(seconds: shot.startSeconds),
                duration: ForgeRationalTime(seconds: shot.durationSeconds)
            )
            nextShots.append(
                ForgeShot(
                    order: index + 1,
                    timelineRange: range,
                    sourceAudioRange: project.projectType == .musicVideo ? range : nil,
                    prompt: shot.prompt,
                    visualDescription: shot.visualDescription,
                    cameraInstruction: shot.camera,
                    speakerName: shot.speaker,
                    notes: shot.notes
                )
            )
        }
        for (order, lockedShot) in locked where !nextShots.contains(where: { $0.id == lockedShot.id }) {
            nextShots.append(lockedShot)
        }
        project.auteur.shots = nextShots.sorted { $0.order < $1.order }
        project.auteur.stage = .storyboardReview
        project.modifiedAt = Date()
    }

    static func deterministicPlan(for project: ForgeProject) -> ForgePlannerPlanDTO {
        let duration = max(4, project.auteur.targetDuration.seconds)
        let soundtrackDuration = project.assets.first(where: { $0.id == project.timeline.soundtrackAssetID })?.duration?.seconds
        let total = soundtrackDuration ?? duration
        let shotLength = min(4.0, max(2.0, total / 6))
        var cursor = 0.0
        var shots: [ForgePlannerShotDTO] = []
        var scenes: [ForgePlannerSceneDTO] = []
        var index = 1
        let idea = project.auteur.idea.isEmpty ? project.name : project.auteur.idea
        while cursor < total - 0.05 {
            let length = min(shotLength, total - cursor)
            let id = "shot-\(index)"
            shots.append(
                ForgePlannerShotDTO(
                    id: id,
                    sceneID: "scene-\(index)",
                    startSeconds: cursor,
                    durationSeconds: length,
                    prompt: "\(idea). Shot \(index).",
                    visualDescription: "\(project.auteur.visualStyle) \(idea)".trimmingCharacters(in: .whitespaces),
                    camera: index % 2 == 0 ? "Slow dolly in" : "Locked off, medium shot",
                    speaker: project.auteur.characterNames.first,
                    notes: nil
                )
            )
            scenes.append(
                ForgePlannerSceneDTO(
                    id: "scene-\(index)",
                    purpose: "Beat \(index)",
                    startSeconds: cursor,
                    durationSeconds: length,
                    location: project.auteur.locationNames.first,
                    characters: project.auteur.characterNames,
                    visualProgression: idea
                )
            )
            cursor += length
            index += 1
            if index > 24 { break }
        }
        let treatment = [
            project.auteur.idea,
            project.auteur.tone,
            project.auteur.visualStyle
        ].filter { !$0.isEmpty }.joined(separator: " · ")
        return ForgePlannerPlanDTO(
            treatment: treatment.isEmpty ? idea : treatment,
            scenes: scenes,
            shots: shots
        )
    }

    static func systemPrompt() -> String {
        """
        You are Citadel Forge Auteur, a local planning assistant.
        Return ONLY JSON with keys treatment, scenes, shots.
        scenes[].id, purpose, startSeconds, durationSeconds, location, characters, visualProgression
        shots[].id, sceneID, startSeconds, durationSeconds, prompt, visualDescription, camera, speaker, notes
        Do not change total duration, soundtrack timing, or named characters.
        Shot times must be exact seconds from the start of the source soundtrack when present.
        """
    }

    static func userPrompt(project: ForgeProject, analysis: ForgeAudioAnalysis?) -> String {
        var lines = [
            "Project: \(project.name)",
            "Type: \(project.projectType.rawValue)",
            "Idea: \(project.auteur.idea)",
            "Tone: \(project.auteur.tone)",
            "Style: \(project.auteur.visualStyle)",
            "Duration: \(project.auteur.targetDuration.seconds) seconds",
            "Characters: \(project.auteur.characterNames.joined(separator: ", "))",
            "Locations: \(project.auteur.locationNames.joined(separator: ", "))"
        ]
        if let analysis {
            lines.append("Audio duration: \(analysis.duration.seconds)")
            if let bpm = analysis.bpm {
                lines.append("Estimated BPM: \(bpm) (confidence \(analysis.bpmConfidence))")
            }
            lines.append("Sections: \(analysis.sectionBoundaries.map { String(format: "%.2f", $0) }.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
    }

    static func plan(
        project: ForgeProject,
        backend: (any ForgePlanningBackend)?,
        analysis: ForgeAudioAnalysis?
    ) async throws -> ForgePlannerPlanDTO {
        if let backend {
            do {
                let raw = try await backend.complete(
                    system: systemPrompt(),
                    user: userPrompt(project: project, analysis: analysis)
                )
                let parsed = try parsePlan(from: raw)
                return try validate(parsed, project: project)
            } catch {
                ForgeLog.error(ForgeLog.auteur, "Planner pass failed, requesting repair: \(error.localizedDescription)")
                let repair = try await backend.complete(
                    system: systemPrompt() + "\nRepair the previous JSON so it validates.",
                    user: "Previous error: \(error.localizedDescription)\n\n\(userPrompt(project: project, analysis: analysis))"
                )
                if let parsed = try? parsePlan(from: repair), let valid = try? validate(parsed, project: project) {
                    return valid
                }
            }
        }
        return try validate(deterministicPlan(for: project), project: project)
    }
}

enum ForgeTimelineAssembler {
    static func assemble(project: inout ForgeProject, shotAssets: [UUID: UUID]) {
        var clips: [ForgeTimelineClip] = []
        for shot in project.auteur.shots.sorted(by: { $0.order < $1.order }) {
            let assetID = shot.activeVersionID ?? shot.outputAssetID ?? shotAssets[shot.id]
            guard let assetID else { continue }
            clips.append(
                ForgeTimelineClip(
                    assetID: assetID,
                    range: shot.timelineRange,
                    sourceRange: shot.sourceAudioRange,
                    lane: .video,
                    shotID: shot.id
                )
            )
        }
        if let soundtrack = project.timeline.soundtrackAssetID,
           let duration = project.assets.first(where: { $0.id == soundtrack })?.duration {
            clips.append(
                ForgeTimelineClip(
                    assetID: soundtrack,
                    range: ForgeTimeRange(start: .zero, duration: duration),
                    sourceRange: ForgeTimeRange(start: .zero, duration: duration),
                    lane: .audio
                )
            )
        }
        project.timeline.clips = clips
    }
}
