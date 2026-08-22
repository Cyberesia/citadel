import XCTest
@testable import Citadel

final class ForgeDomainTests: XCTestCase {
    func testProjectRoundTrip() throws {
        var project = ForgeProject(name: "Night Drive", projectType: .musicVideo)
        project.assets.append(ForgeAsset(kind: .music, displayName: "song", duration: ForgeRationalTime(seconds: 12)))
        project.timeline.soundtrackAssetID = project.assets[0].id
        let data = try JSONEncoder().encode(project)
        let decoded = try JSONDecoder().decode(ForgeProject.self, from: data)
        XCTAssertEqual(decoded.name, "Night Drive")
        XCTAssertEqual(decoded.schemaVersion, ForgeProject.currentSchemaVersion)
        XCTAssertEqual(decoded.render.audioDisposition, .sourceMaster)
        XCTAssertEqual(decoded.assets.first?.kind, .music)
    }

    func testSchemaMigrationFromMissingVersion() throws {
        var project = ForgeProject(name: "Legacy")
        project.schemaVersion = 0
        var object = try JSONSerialization.jsonObject(with: try JSONEncoder().encode(project)) as! [String: Any]
        object.removeValue(forKey: "schemaVersion")
        let data = try JSONSerialization.data(withJSONObject: object)
        let migrated = try ForgeProjectSchema.migrate(data: data)
        XCTAssertEqual(migrated.schemaVersion, 1)
        XCTAssertEqual(migrated.extras["migratedFromMissingSchema"], "true")
    }

    func testAssetProvenancePreserved() throws {
        var asset = ForgeAsset(kind: .generatedImage, displayName: "still")
        asset.provenance = ForgeProvenance(modelID: "forge.demo.image", seed: 42, prompt: "a lantern")
        var project = ForgeProject(name: "Stills", projectType: .imageCollection)
        project.upsertAsset(asset)
        let decoded = try JSONDecoder().decode(ForgeProject.self, from: try JSONEncoder().encode(project))
        XCTAssertEqual(decoded.assets.first?.provenance.seed, 42)
        XCTAssertEqual(decoded.assets.first?.provenance.prompt, "a lantern")
    }

    func testShotTimingAndSoundtrackLock() {
        let range = ForgeTimeRange(start: ForgeRationalTime(seconds: 21.2), duration: ForgeRationalTime(seconds: 4.6))
        var shot = ForgeShot(order: 7, timelineRange: range, sourceAudioRange: range)
        XCTAssertEqual(shot.timelineRange.start.seconds, shot.sourceAudioRange?.start.seconds)
        XCTAssertEqual(shot.timelineRange.end.seconds, 25.8, accuracy: 0.01)
        shot.locked = true
        XCTAssertTrue(shot.locked)
    }

    func testParameterValidationChoices() {
        let spec = ForgeParameterSpec(id: "fps", label: "fps", kind: .choice, default: .choice("24"), choices: ["24", "30"])
        XCTAssertTrue(spec.choices.contains("24"))
        XCTAssertEqual(spec.default?.stringValue, "24")
    }

    func testCapabilityMatching() {
        let registry = ForgeModelRegistry(includeDemo: true)
        XCTAssertFalse(registry.descriptors(supporting: .textToVideo).isEmpty)
        XCTAssertNotNil(registry.descriptor(id: "forge.demo.image"))
        XCTAssertTrue(ForgeModelCatalog.ltx25.supports(.firstLastFrame))
        XCTAssertFalse(ForgeModelCatalog.fluxFamily.supports(.textToVideo))
    }
}

final class ForgeJobTests: XCTestCase {
    func testValidAndInvalidTransitions() throws {
        XCTAssertTrue(ForgeJobTransition.canTransition(from: .queued, to: .resolvingModel))
        XCTAssertFalse(ForgeJobTransition.canTransition(from: .succeeded, to: .running))
        XCTAssertThrowsError(try ForgeJobTransition.validate(from: .failed, to: .running))
        XCTAssertNoThrow(try ForgeJobTransition.validate(from: .failed, to: .queued))
    }

    func testQueueCancellationFailureAndRetry() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("forge-jobs-\(UUID().uuidString).json")
        let queue = ForgeJobQueue(storeURL: url)
        var job = ForgeJobRecord(kind: .imageGeneration, requestSummary: "lantern")
        job = try await queue.enqueue(job)
        _ = try await queue.transition(id: job.id, to: .resolvingModel)
        _ = try await queue.cancel(id: job.id)
        let cancelled = await queue.job(id: job.id)
        XCTAssertEqual(cancelled?.status, .cancelled)

        var failed = ForgeJobRecord(kind: .videoGeneration, requestSummary: "clip")
        failed = try await queue.enqueue(failed)
        _ = try await queue.transition(id: failed.id, to: .resolvingModel)
        _ = try await queue.transition(id: failed.id, to: .waitingForResources)
        _ = try await queue.transition(id: failed.id, to: .preparing)
        _ = try await queue.transition(id: failed.id, to: .running)
        _ = try await queue.transition(id: failed.id, to: .failed)
        let retried = try await queue.retry(id: failed.id)
        XCTAssertEqual(retried.status, .queued)
    }

    func testInterruptedRecovery() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("forge-jobs-\(UUID().uuidString).json")
        let queue = ForgeJobQueue(storeURL: url)
        var job = ForgeJobRecord(kind: .videoGeneration, requestSummary: "in-flight")
        job = try await queue.enqueue(job)
        _ = try await queue.transition(id: job.id, to: .resolvingModel)
        _ = try await queue.transition(id: job.id, to: .waitingForResources)
        _ = try await queue.transition(id: job.id, to: .preparing)
        _ = try await queue.transition(id: job.id, to: .running)
        let restored = ForgeJobQueue(storeURL: url)
        try await restored.restore()
        let recovered = await restored.job(id: job.id)
        XCTAssertEqual(recovered?.status, .interrupted)
    }
}

final class ForgeResourceTests: XCTestCase {
    func testLightJobAdmittedWhileHeavySerializes() async throws {
        let coordinator = ForgeResourceCoordinator(profile: ForgeHardwareProfile.current())
        try await coordinator.admit(jobID: UUID(), kind: .auteurPlanning, requiredBytes: 1)
        let heavy = UUID()
        try await coordinator.admit(jobID: heavy, kind: .videoGeneration, requiredBytes: 1)
        do {
            try await coordinator.admit(jobID: UUID(), kind: .videoGeneration, requiredBytes: 1)
            XCTFail("Second heavy job should not be admitted")
        } catch {
            XCTAssertTrue(error is ForgeError)
        }
        await coordinator.release(jobID: heavy)
        try await coordinator.admit(jobID: UUID(), kind: .videoGeneration, requiredBytes: 1)
    }

    func testConstrainedMemoryDecision() {
        var profile = ForgeHardwareProfile.current()
        profile.architecture = "arm64"
        profile.physicalMemoryBytes = 8 * 1_073_741_824
        let estimate = ForgeModelResourceEstimate(unifiedMemoryBytes: 24 * 1_073_741_824, downloadBytes: 1, isEstimate: true)
        XCTAssertEqual(profile.compatibility(for: estimate), .constrained)
        let light = ForgeModelResourceEstimate(unifiedMemoryBytes: 2 * 1_073_741_824, downloadBytes: 1, isEstimate: true)
        XCTAssertEqual(profile.compatibility(for: light), .excellent)
        profile.architecture = "x86_64"
        XCTAssertEqual(profile.compatibility(for: light), .unsupported)
    }
}

final class ForgeModelRegistryTests: XCTestCase {
    func testInstalledVersusReady() async {
        let runtime = ForgeRuntimeManager()
        let flux = ForgeModelCatalog.fluxFamily
        let availability = await runtime.availability(for: flux)
        XCTAssertFalse(availability.runtimeSupported)
        XCTAssertNotEqual(availability.installationState, .ready)
        XCTAssertTrue(
            availability.installationState == .notInstalled
                || availability.installationState == .runtimeUnavailable
        )

        let demo = ForgeModelCatalog.demoDescriptors()[0]
        let demoAvailability = await runtime.availability(for: demo)
        XCTAssertTrue(demoAvailability.runtimeSupported)
        XCTAssertEqual(demoAvailability.installationState, .ready)
    }

    func testPublicWeightSourcesAreLinked() {
        XCTAssertEqual(ForgeModelCatalog.sdxlTurbo.huggingFaceRepoID, "stabilityai/sdxl-turbo")
        XCTAssertTrue(ForgeModelCatalog.sdxlTurbo.offersInstall)
        XCTAssertEqual(ForgeModelCatalog.sdxlTurbo.runtimeKind, .nativeMLXMedia)
        XCTAssertEqual(ForgeModelCatalog.ltx25.huggingFaceRepoID, "ddalcu/LTX-2.5-MLX-Serve-4bit")
        XCTAssertTrue(ForgeModelCatalog.ltx25.offersInstall)
        XCTAssertTrue(ForgeModelCatalog.ltx25.hasCitadelRuntime)
        XCTAssertEqual(ForgeModelCatalog.ltx25.runtimeKind, .managedExternalMLX)
        XCTAssertEqual(ForgeModelCatalog.ltx23.huggingFaceRepoID, "PocketAiHub/LTX-2.3-Distilled-MLX")
        XCTAssertTrue(ForgeModelCatalog.ltx23.offersInstall)
        XCTAssertEqual(ForgeModelCatalog.ltx23.runtimeKind, .managedExternalMLX)
        XCTAssertEqual(ForgeModelCatalog.ltx23.ltxTextEncoderRepoID, ForgeMLXPythonRuntime.ltxTextEncoderRepoID)
        XCTAssertTrue(ForgeModelCatalog.fluxFamily.license.hasOpenableURL)
        XCTAssertTrue(ForgeModelCatalog.fluxFamily.offersInstall)
        XCTAssertFalse(ForgeModelCatalog.fluxFamily.hasCitadelRuntime)
        XCTAssertFalse(ForgeModelCatalog.qwenImage.hasCitadelRuntime)
        XCTAssertFalse(ForgeModelCatalog.krea.hasCitadelRuntime)
        XCTAssertTrue(ForgeModelCatalog.sdxlTurbo.hasCitadelRuntime)
        XCTAssertEqual(ForgeModelCatalog.h3.huggingFaceRepoID, "ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit")
        XCTAssertTrue(ForgeModelCatalog.h3.offersInstall)
        XCTAssertTrue(ForgeModelCatalog.h3.hasCitadelRuntime)
        XCTAssertTrue(ForgeModelCatalog.h3.variants.contains(where: { $0.pipeline == "FL2VA" && $0.turboAvailable }))
        XCTAssertTrue(ForgeModelCatalog.h3.variants.contains(where: { $0.pipeline == "Ref2VA" }))
        XCTAssertEqual(ForgeModelCatalog.museTalk.huggingFaceRepoID, "mlx-community/MuseTalk-1.5-q8")
        XCTAssertTrue(ForgeModelCatalog.museTalk.offersInstall)
        XCTAssertEqual(ForgeModelCatalog.museTalk.catalogSection, .postProduction)
        XCTAssertTrue(ForgeModelCatalog.minimaxMusic.offersInstall)
        XCTAssertEqual(ForgeModelCatalog.minimaxMusic.huggingFaceRepoID, "ddalcu/MiniMax-Music3-MLX-Serve-8bit")
        XCTAssertTrue(ForgeModelCatalog.aceStep.offersInstall)
    }

    func testHuggingFaceFileFilterKeepsNestedMediaWeights() {
        let files = [
            CoworkMLXKleeHFFileEntry(type: "file", path: "transformer-distilled.safetensors", size: 100),
            CoworkMLXKleeHFFileEntry(type: "file", path: "gemma4-12b-ltx-v1/model.safetensors", size: 100),
            CoworkMLXKleeHFFileEntry(type: "file", path: "gemma4-12b-ltx-v1/tokenizer.json", size: 10),
            CoworkMLXKleeHFFileEntry(type: "file", path: "README.md", size: 1),
            CoworkMLXKleeHFFileEntry(type: "file", path: "LICENSE.md", size: 1)
        ]
        let filtered = CoworkMLXKleeHuggingFaceAPI.filterFiles(files)
        XCTAssertTrue(filtered.contains(where: { $0.path.hasSuffix("transformer-distilled.safetensors") }))
        XCTAssertTrue(filtered.contains(where: { $0.path == "gemma4-12b-ltx-v1/model.safetensors" }))
        XCTAssertTrue(filtered.contains(where: { $0.path.hasSuffix("tokenizer.json") }))
        XCTAssertFalse(filtered.contains(where: { $0.path == "README.md" }))
    }

    func testSDXLTurboReportsNativeRuntime() async {
        let model = ForgeModelCatalog.sdxlTurbo
        let availability = await ForgeRuntimeManager().availability(for: model)
        XCTAssertTrue(availability.runtimeSupported)
        if availability.installed {
            XCTAssertEqual(availability.installationState, .ready)
        } else {
            XCTAssertEqual(availability.installationState, .notInstalled)
        }
        let flux = await ForgeRuntimeManager().availability(for: ForgeModelCatalog.fluxFamily)
        XCTAssertFalse(flux.runtimeSupported)
        XCTAssertNotEqual(flux.installationState, .ready)

        let ltx = ForgeModelCatalog.ltx25
        let ltxAvailability = await ForgeRuntimeManager().availability(for: ltx)
        XCTAssertTrue(ltx.hasCitadelRuntime)
        if ltxAvailability.installed {
            XCTAssertEqual(ltxAvailability.installationState, .ready)
        } else {
            XCTAssertEqual(ltxAvailability.installationState, .notInstalled)
        }
    }

    func testHuggingFaceAuthFailureExplainsLicenseSteps() {
        let error = CoworkMLXKleeDownloadError.failed("HTTP 401 downloading ae.safetensors")
        let message = CoworkMLXDownloadUserFacing.message(
            for: error,
            repoID: "black-forest-labs/FLUX.1-schnell",
            hasToken: false
        )
        XCTAssertTrue(CoworkMLXDownloadUserFacing.isHuggingFaceAuthFailure(error.localizedDescription))
        XCTAssertTrue(message.contains("FLUX.1-schnell"))
        XCTAssertTrue(message.contains("Access Tokens") || message.contains("token") || message.contains("jeton"))
        XCTAssertTrue(message.contains("1."))
        XCTAssertTrue(message.contains("2."))
        XCTAssertTrue(message.contains("3."))
    }

    func testHuggingFaceAuthorizationHeader() {
        var request = URLRequest(url: URL(string: "https://huggingface.co/black-forest-labs/FLUX.1-schnell")!)
        CoworkHuggingFaceTokenStore.applyAuthorization(to: &request, token: "hf_test_token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer hf_test_token")
        var anonymous = URLRequest(url: URL(string: "https://huggingface.co")!)
        CoworkHuggingFaceTokenStore.applyAuthorization(to: &anonymous, token: "")
        XCTAssertNil(anonymous.value(forHTTPHeaderField: "Authorization"))
    }

    func testParameterSchemaOnVideoFamily() {
        let ltx = ForgeModelCatalog.ltx25
        XCTAssertNotNil(ltx.parameter(id: "startFrame"))
        XCTAssertNotNil(ltx.parameter(id: "nativeAudio"))
        let duration = ltx.parameter(id: "duration")
        XCTAssertEqual(duration?.choices, ["1", "2", "3", "4"])
        XCTAssertEqual(duration?.default?.stringValue, "4")
        let fps = ltx.parameter(id: "fps")
        XCTAssertEqual(fps?.choices, ["24", "25"])
        XCTAssertEqual(fps?.default?.stringValue, "24")
        let ltx23 = ForgeModelCatalog.ltx23.parameter(id: "duration")
        XCTAssertEqual(ltx23?.choices, ["1", "2"])
        let flux = ForgeModelCatalog.fluxFamily
        XCTAssertNil(flux.parameter(id: "startFrame"))
    }

    func testLTXFrameBudgetSnapsToModelLimits() {
        XCTAssertEqual(ForgeVideoTiming.durationChoices(maxFrames: 97), ["1", "2", "3", "4"])
        XCTAssertEqual(ForgeVideoTiming.durationChoices(maxFrames: 49), ["1", "2"])
        XCTAssertEqual(
            ForgeVideoTiming.frameCount(duration: 4, fps: 24, minFrames: 9, maxFrames: 97),
            97
        )
        XCTAssertEqual(
            ForgeVideoTiming.frameCount(duration: 16, fps: 24, minFrames: 9, maxFrames: 97),
            97
        )
        XCTAssertEqual(
            ForgeVideoTiming.frameCount(duration: 4, fps: 24, minFrames: 9, maxFrames: 49),
            49
        )
    }
}

final class ForgeAuteurTests: XCTestCase {
    func testMalformedJSONRejectedThenDeterministicRepair() throws {
        XCTAssertThrowsError(try ForgeAuteurPlanner.parsePlan(from: "not json"))
        var project = ForgeProject(name: "Clip", projectType: .musicVideo)
        project.auteur.targetDuration = ForgeRationalTime(seconds: 12)
        let dto = try ForgeAuteurPlanner.validate(ForgeAuteurPlanner.deterministicPlan(for: project), project: project)
        XCTAssertFalse(dto.shots.isEmpty)
        XCTAssertEqual(Set(dto.shots.map(\.id)).count, dto.shots.count)
    }

    func testDuplicateShotIDsRejected() {
        let dto = ForgePlannerPlanDTO(
            treatment: "x",
            scenes: [],
            shots: [
                ForgePlannerShotDTO(id: "a", sceneID: nil, startSeconds: 0, durationSeconds: 2, prompt: "a", visualDescription: "a", camera: nil, speaker: nil, notes: nil),
                ForgePlannerShotDTO(id: "a", sceneID: nil, startSeconds: 2, durationSeconds: 2, prompt: "b", visualDescription: "b", camera: nil, speaker: nil, notes: nil)
            ]
        )
        XCTAssertThrowsError(try ForgeAuteurPlanner.validate(dto, project: ForgeProject(name: "x")))
    }

    func testSourceSoundtrackBoundsAndLock() throws {
        var project = ForgeProject(name: "MV", projectType: .musicVideo)
        let song = ForgeAsset(kind: .music, displayName: "song", duration: ForgeRationalTime(seconds: 8))
        project.upsertAsset(song)
        project.timeline.soundtrackAssetID = song.id
        let overflow = ForgePlannerPlanDTO(
            treatment: "t",
            scenes: [],
            shots: [
                ForgePlannerShotDTO(id: "s1", sceneID: nil, startSeconds: 0, durationSeconds: 12, prompt: "p", visualDescription: "v", camera: nil, speaker: nil, notes: nil)
            ]
        )
        XCTAssertThrowsError(try ForgeAuteurPlanner.validate(overflow, project: project))

        let ok = ForgeAuteurPlanner.deterministicPlan(for: project)
        let valid = try ForgeAuteurPlanner.validate(ok, project: project)
        ForgeAuteurPlanner.apply(valid, to: &project, preserveLocked: false)
        project.auteur.shots[0].locked = true
        let originalID = project.auteur.shots[0].id
        var next = valid
        next.shots[0].prompt = "changed"
        ForgeAuteurPlanner.apply(next, to: &project, preserveLocked: true)
        XCTAssertEqual(project.auteur.shots.first(where: { $0.locked })?.id, originalID)
        XCTAssertEqual(project.auteur.shots.first?.sourceAudioRange?.start.seconds, project.auteur.shots.first?.timelineRange.start.seconds)
    }

    func testExactAudioRangesOnMusicVideoShots() throws {
        var project = ForgeProject(name: "MV", projectType: .musicVideo)
        project.auteur.targetDuration = ForgeRationalTime(seconds: 10)
        let song = ForgeAsset(kind: .music, displayName: "song", duration: ForgeRationalTime(seconds: 10))
        project.upsertAsset(song)
        project.timeline.soundtrackAssetID = song.id
        let dto = try ForgeAuteurPlanner.validate(ForgeAuteurPlanner.deterministicPlan(for: project), project: project)
        ForgeAuteurPlanner.apply(dto, to: &project, preserveLocked: false)
        for shot in project.auteur.shots {
            XCTAssertEqual(shot.sourceAudioRange?.start.seconds ?? -1, shot.timelineRange.start.seconds, accuracy: 0.001)
            XCTAssertEqual(shot.sourceAudioRange?.duration.seconds ?? -1, shot.timelineRange.duration.seconds, accuracy: 0.001)
        }
    }
}

final class ForgeMediaMathTests: XCTestCase {
    func testCMTimeSerialization() throws {
        let time = ForgeRationalTime(seconds: 1.5, timescale: 600)
        let data = try JSONEncoder().encode(time)
        let decoded = try JSONDecoder().decode(ForgeRationalTime.self, from: data)
        XCTAssertEqual(decoded.seconds, 1.5, accuracy: 0.0001)
        XCTAssertEqual(decoded.cmTime.seconds, 1.5, accuracy: 0.0001)
    }

    func testFrameConversion() {
        let time = ForgeFrameMath.time(forFrame: 48, fps: 24)
        XCTAssertEqual(time.seconds, 2, accuracy: 0.001)
        XCTAssertEqual(ForgeFrameMath.frame(for: time, fps: 24), 48)
    }

    func testShotBoundaries() {
        let a = ForgeTimeRange(start: ForgeRationalTime(seconds: 0), duration: ForgeRationalTime(seconds: 2))
        let b = ForgeTimeRange(start: ForgeRationalTime(seconds: 2), duration: ForgeRationalTime(seconds: 2))
        XCTAssertFalse(a.overlaps(b))
        XCTAssertTrue(a.contains(ForgeRationalTime(seconds: 1)))
    }
}

final class ForgePersistenceTests: XCTestCase {
    func testAtomicSaveReloadAndJobRecovery() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("forge-store-\(UUID().uuidString)", isDirectory: true)
        let store = ForgeProjectStore(root: root)
        var project = ForgeProject(name: "Persist")
        try await store.save(project)
        project.name = "Persist 2"
        try await store.save(project)
        let loaded = try await store.load(id: project.id)
        XCTAssertEqual(loaded.name, "Persist 2")

        let jobsURL = root.appendingPathComponent("jobs.json")
        let queue = ForgeJobQueue(storeURL: jobsURL)
        var job = ForgeJobRecord(kind: .export, requestSummary: "export")
        job = try await queue.enqueue(job)
        _ = try await queue.transition(id: job.id, to: .resolvingModel)
        let restored = ForgeJobQueue(storeURL: jobsURL)
        try await restored.restore()
        let recovered = await restored.job(id: job.id)
        XCTAssertEqual(recovered?.status, .interrupted)
    }
}

final class ForgePointerConventionTests: XCTestCase {
    func testForgeViewsPairTapGesturesWithPrismClickable() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/GUI/Views/Forge", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let source = try String(contentsOf: file)
            if source.contains(".onTapGesture") {
                XCTAssertTrue(
                    source.contains(".prismClickable()"),
                    "\(file.lastPathComponent) uses onTapGesture without prismClickable()"
                )
            }
        }
    }
}

private struct FakePlanner: ForgePlanningBackend {
    var modelID: String { "fake" }
    var output: String
    func complete(system: String, user: String) async throws -> String { output }
}

final class ForgePipelineIntegrationTests: XCTestCase {
    func testMusicVideoPlanAssembleExportAndReload() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("forge-e2e-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = ForgeProjectStore(root: root.appendingPathComponent("Projects", isDirectory: true))
        var project = ForgeProject(name: "E2E Clip", projectType: .musicVideo)
        project.auteur.idea = "Neon rain"
        project.auteur.targetDuration = ForgeRationalTime(seconds: 4)
        project.targetResolution = ForgeResolution(width: 320, height: 180)
        project.frameRate = 12

        let audioURL = root.appendingPathComponent("song.wav")
        try ForgeMediaPipeline.writeToneWAV(duration: 4, frequency: 220, to: audioURL)
        var song = try await ForgeMediaPipeline.probe(url: audioURL)
        song.kind = .music
        song.relativePath = "Assets/song.wav"
        let assetsDir = ForgeStorage.projectDirectory(id: project.id).appendingPathComponent("Assets", isDirectory: true)
        // Store uses its own root; write into the store project directory after first save.
        try await store.save(project)
        let projectDir = root.appendingPathComponent("Projects/\(project.id.uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: projectDir.appendingPathComponent("Assets"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: projectDir.appendingPathComponent("Renders"), withIntermediateDirectories: true)
        let destAudio = projectDir.appendingPathComponent("Assets/song.wav")
        if !FileManager.default.fileExists(atPath: destAudio.path) {
            try FileManager.default.copyItem(at: audioURL, to: destAudio)
        }
        song.duration = ForgeRationalTime(seconds: 4)
        project.upsertAsset(song)
        project.timeline.soundtrackAssetID = song.id

        let analysis = try await ForgeAudioAnalyzer.analyze(url: audioURL)
        XCTAssertGreaterThan(analysis.duration.seconds, 3)

        let dto = try await ForgeAuteurPlanner.plan(project: project, backend: nil, analysis: analysis)
        ForgeAuteurPlanner.apply(dto, to: &project, preserveLocked: false)
        XCTAssertFalse(project.auteur.shots.isEmpty)
        let issues = ForgeContinuityValidator.validate(project: project)
        XCTAssertTrue(issues.isEmpty, issues.joined(separator: ", "))

        var shotAssets: [UUID: UUID] = [:]
        for shot in project.auteur.shots {
            let clip = projectDir.appendingPathComponent("Renders/\(shot.id.uuidString).mp4")
            try await ForgeMediaPipeline.writeSilentVideo(
                duration: max(0.5, shot.timelineRange.duration.seconds),
                size: CGSize(width: 160, height: 90),
                fps: 12,
                color: (0.2, 0.25, 0.3),
                to: clip
            )
            var asset = ForgeAsset(
                kind: .generatedVideo,
                displayName: "Shot \(shot.order)",
                relativePath: "Renders/\(shot.id.uuidString).mp4",
                duration: shot.timelineRange.duration
            )
            project.upsertAsset(asset)
            if let index = project.auteur.shots.firstIndex(where: { $0.id == shot.id }) {
                project.auteur.shots[index].outputAssetID = asset.id
                project.auteur.shots[index].activeVersionID = asset.id
                project.auteur.shots[index].status = .succeeded
            }
            shotAssets[shot.id] = asset.id
        }
        ForgeTimelineAssembler.assemble(project: &project, shotAssets: shotAssets)
        XCTAssertFalse(project.timeline.videoClips.isEmpty)
        XCTAssertEqual(project.timeline.soundtrackAssetID, song.id)

        let exportURL = root.appendingPathComponent("export.mp4")
        let urls = project.timeline.videoClips.compactMap { clip -> URL? in
            project.asset(id: clip.assetID).flatMap { asset in
                asset.relativePath.map { projectDir.appendingPathComponent($0) }
            }
        }
        try await ForgeMediaPipeline.concatenate(urls: urls, to: exportURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportURL.path))

        try await store.save(project)
        let reloaded = try await store.load(id: project.id)
        XCTAssertEqual(reloaded.auteur.shots.count, project.auteur.shots.count)
        XCTAssertEqual(reloaded.timeline.soundtrackAssetID, song.id)
    }
}
