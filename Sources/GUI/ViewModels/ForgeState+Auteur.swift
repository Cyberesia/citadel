import Foundation
import AppKit
import UniformTypeIdentifiers

extension ForgeState {
    func planAuteur() {
        guard var project = selectedProject else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                var analysis: ForgeAudioAnalysis?
                if project.projectType == .musicVideo,
                   let soundtrackID = project.timeline.soundtrackAssetID,
                   let asset = project.asset(id: soundtrackID),
                   let url = await store.fileURL(for: asset, in: project) {
                    analysis = try await ForgeAudioAnalyzer.analyze(url: url)
                    if let duration = analysis?.duration {
                        project.auteur.targetDuration = duration
                    }
                    project.auteur.stage = .sourceAnalysis
                }
                project.auteur.stage = .treatment
                persist(project)
                let backend = await runtime.planningBackend() ?? installedPlannerModelID().map { ForgeCitadelLLMProvider(modelID: $0) }
                let dto = try await ForgeAuteurPlanner.plan(project: project, backend: backend, analysis: analysis)
                ForgeAuteurPlanner.apply(dto, to: &project, preserveLocked: true)
                let issues = ForgeContinuityValidator.validate(project: project)
                if !issues.isEmpty {
                    lastError = issues.joined(separator: "\n")
                }
                let run = ForgeAuteurRun(
                    projectType: project.projectType,
                    stage: project.auteur.stage,
                    renderedShotCount: project.auteur.shots.filter { $0.outputAssetID != nil }.count,
                    totalShotCount: project.auteur.shots.count
                )
                project.auteur.lastRunID = run.id
                project.auteurRuns.insert(run, at: 0)
                persist(project)
                if project.auteur.reviewMode == .automatic {
                    renderUnlockedShots()
                }
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func renderUnlockedShots() {
        guard let project = selectedProject else { return }
        let issues = ForgeContinuityValidator.validate(project: project)
        if !issues.isEmpty {
            alertMessage = issues.joined(separator: "\n")
            return
        }
        let descriptor = registry.descriptor(id: "forge.demo.video")
            ?? visibleModels(for: .video).first(where: { availability[$0.id]?.installationState == .ready })
        guard let descriptor else {
            alertMessage = L10n.forgeErrorRuntimeUnavailable(L10n.forgeModalityVideo)
            return
        }
        for shot in project.auteur.shots where !shot.locked && shot.outputAssetID == nil {
            render(shot: shot, descriptor: descriptor)
        }
    }

    func render(shot: ForgeShot, descriptor: ForgeModelDescriptor) {
        guard var project = selectedProject else { return }
        let compiled = ForgePromptCompiler.compile(shot: shot, descriptor: descriptor)
        var record = ForgeJobRecord(
            kind: .videoGeneration,
            projectID: project.id,
            providerID: descriptor.id,
            modelID: descriptor.id,
            requestSummary: "Shot \(shot.order)",
            prompt: compiled,
            seed: shot.seed,
            parameters: shot.parameters,
            shotID: shot.id
        )
        if case .decimal? = record.parameters["duration"] {
        } else {
            record.parameters["duration"] = .decimal(shot.timelineRange.duration.seconds)
        }
        mutateProject { proj in
            if let index = proj.auteur.shots.firstIndex(where: { $0.id == shot.id }) {
                proj.auteur.shots[index].status = .queued
            }
            proj.auteur.stage = .renderQueue
        }
        Task {
            do {
                record = try await jobsQueue.enqueue(record)
                await refreshJobs()
                run(job: record, descriptor: descriptor)
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func retake(shot: ForgeShot) {
        guard let descriptor = registry.descriptor(id: shot.modelID ?? draft.modelID ?? "forge.demo.video") else { return }
        render(shot: shot, descriptor: descriptor)
    }

    func lockShot(_ shot: ForgeShot, locked: Bool) {
        mutateProject { project in
            if let index = project.auteur.shots.firstIndex(where: { $0.id == shot.id }) {
                project.auteur.shots[index].locked = locked
                project.auteur.shots[index].status = locked ? .locked : .planned
            }
        }
    }

    func deleteShot(_ shot: ForgeShot) {
        mutateProject { project in
            project.auteur.shots.removeAll { $0.id == shot.id }
            for index in project.auteur.shots.indices {
                project.auteur.shots[index].order = index + 1
            }
        }
    }

    func duplicateShot(_ shot: ForgeShot) {
        mutateProject { project in
            var copy = shot
            copy.id = UUID()
            copy.locked = false
            copy.outputAssetID = nil
            copy.activeVersionID = nil
            copy.order = shot.order + 1
            project.auteur.shots.append(copy)
            project.auteur.shots.sort { $0.order < $1.order }
            for index in project.auteur.shots.indices {
                project.auteur.shots[index].order = index + 1
            }
        }
    }

    func assembleTimeline() {
        mutateProject { project in
            var map: [UUID: UUID] = [:]
            for shot in project.auteur.shots {
                if let output = shot.activeVersionID ?? shot.outputAssetID {
                    map[shot.id] = output
                }
            }
            ForgeTimelineAssembler.assemble(project: &project, shotAssets: map)
            project.auteur.stage = .assembly
        }
    }

    func exportCurrentProject() {
        guard let project = selectedProject else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = "\(project.render.filenameStem).mp4"
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let destination = panel.url else { return }
            Task { await self.export(to: destination) }
        }
    }

    func export(to destination: URL) async {
        guard let project = selectedProject else { return }
        do {
            let videoClips = project.timeline.videoClips.sorted { $0.range.start < $1.range.start }
            var urls: [URL] = []
            for clip in videoClips {
                if let asset = project.asset(id: clip.assetID), let url = await store.fileURL(for: asset, in: project) {
                    urls.append(url)
                }
            }
            let temp = ForgeStorage.tempDirectory(jobID: UUID()).appendingPathComponent("export.mp4")
            try await ForgeMediaPipeline.concatenate(urls: urls, to: temp)
            if project.render.audioDisposition == .sourceMaster,
               let soundtrackID = project.timeline.soundtrackAssetID,
               let soundtrack = project.asset(id: soundtrackID),
               let audioURL = await store.fileURL(for: soundtrack, in: project) {
                try await ForgeMediaPipeline.muxVideo(temp, audio: audioURL, to: destination)
            } else {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temp, to: destination)
            }
            NSWorkspace.shared.activateFileViewerSelecting([destination])
        } catch {
            lastError = error.localizedDescription
        }
    }

    func applyEdit(_ kind: ForgeEditOperationKind) {
        guard let asset = selectedAsset, let project = selectedProject else { return }
        if kind == .relipsync {
            pickReplacementAudio { [weak self] audioURL in
                guard let self, let audioURL else { return }
                self.performEdit(kind, asset: asset, project: project, audioURL: audioURL)
            }
            return
        }
        performEdit(kind, asset: asset, project: project, audioURL: nil)
    }

    private func pickReplacementAudio(completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio, .mpeg4Movie, .movie]
        panel.message = L10n.forgeRelipsyncNeedsAudio
        panel.begin { response in
            completion(response == .OK ? panel.url : nil)
        }
    }

    private func performEdit(_ kind: ForgeEditOperationKind, asset: ForgeAsset, project: ForgeProject, audioURL: URL?) {
        Task {
            do {
                let output = ForgeStorage.projectDirectory(id: project.id).appendingPathComponent("Derived", isDirectory: true)
                let sourceURL = await store.fileURL(for: asset, in: project)
                let url = try await ForgeEditProcessor.apply(
                    request: ForgeEditRequest(
                        operation: kind,
                        sourceAssetID: asset.id,
                        instruction: draft.prompt,
                        sourceFileURL: sourceURL,
                        audioFileURL: audioURL
                    ),
                    project: project,
                    outputDirectory: output
                )
                var derived = try await ForgeMediaPipeline.probe(url: url)
                derived.kind = asset.kind
                derived.relativePath = "Derived/\(url.lastPathComponent)"
                derived.provenance.parentAssetID = asset.id
                derived.displayName = "\(kind.rawValue) · \(asset.displayName)"
                mutateProject { proj in
                    proj.upsertAsset(derived)
                    proj.auteur.shots = proj.auteur.shots.map { shot in
                        var next = shot
                        if next.outputAssetID == asset.id {
                            next.versionIDs.append(derived.id)
                            next.activeVersionID = derived.id
                            next.outputAssetID = derived.id
                        }
                        return next
                    }
                }
                selectedAssetID = derived.id
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func attachJobResultsToShots() {
        for job in jobs where job.status == .succeeded {
            guard let shotID = job.shotID, let assetID = job.resultAssetIDs.first else { continue }
            mutateProject { project in
                if let index = project.auteur.shots.firstIndex(where: { $0.id == shotID }) {
                    project.auteur.shots[index].outputAssetID = assetID
                    project.auteur.shots[index].activeVersionID = assetID
                    if !project.auteur.shots[index].versionIDs.contains(assetID) {
                        project.auteur.shots[index].versionIDs.append(assetID)
                    }
                    project.auteur.shots[index].status = .succeeded
                }
            }
        }
    }
}
