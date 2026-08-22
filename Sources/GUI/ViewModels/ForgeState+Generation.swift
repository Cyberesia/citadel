import Foundation
import AppKit
import UniformTypeIdentifiers
import CryptoKit

extension ForgeState {
    func generate() {
        guard var project = selectedProject else {
            surfaceError(L10n.forgeNoProject)
            return
        }
        let prompt = (draft.showEnhanced ? draft.enhancedPrompt : nil) ?? draft.prompt
        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            surfaceError(L10n.forgeErrorInvalidInput(L10n.forgePrompt))
            return
        }
        guard let modelID = draft.modelID, let descriptor = registry.descriptor(id: modelID) else {
            surfaceError(L10n.forgeSelectModel)
            return
        }
        let avail = availability[modelID]
        if avail?.installationState != .ready {
            surfaceError(avail?.reason ?? L10n.forgeErrorRuntimeUnavailable(descriptor.displayName))
            return
        }
        if isGenerating {
            surfaceError(L10n.forgeWaitingForResources)
            return
        }
        let estimate = descriptor.variants.first?.estimate.unifiedMemoryBytes ?? 0
        if !workspace.automaticMemoryOptimization, resourcesShouldWarn(estimate) {
            memoryWarning = true
            return
        }
        enqueueGeneration(project: &project, descriptor: descriptor, prompt: prompt)
    }

    func confirmMemoryAdjustment() {
        draft.preset = .economy
        applyDefaultParameters()
        memoryWarning = false
        generate()
    }

    func dismissMemoryWarning(keepSettings: Bool) {
        memoryWarning = false
        if keepSettings {
            workspace.automaticMemoryOptimization = false
            generateUnchecked()
        }
    }

    func generateAnyway() {
        memoryWarning = false
        generateUnchecked()
    }

    private func generateUnchecked() {
        guard var project = selectedProject, let modelID = draft.modelID, let descriptor = registry.descriptor(id: modelID) else { return }
        let prompt = (draft.showEnhanced ? draft.enhancedPrompt : nil) ?? draft.prompt
        enqueueGeneration(project: &project, descriptor: descriptor, prompt: prompt)
    }

    private func resourcesShouldWarn(_ required: UInt64) -> Bool {
        required > hardware.physicalMemoryBytes / 2
    }

    private func enqueueGeneration(project: inout ForgeProject, descriptor: ForgeModelDescriptor, prompt: String) {
        let kind: ForgeJobKind
        switch draft.modality {
        case .image: kind = .imageGeneration
        case .video: kind = .videoGeneration
        default: kind = .audioGeneration
        }
        var record = ForgeJobRecord(
            kind: kind,
            projectID: project.id,
            providerID: descriptor.id,
            modelID: descriptor.id,
            requestSummary: String(prompt.prefix(80)),
            prompt: prompt,
            seed: draft.seed,
            parameters: draft.parameters
        )
        Task {
            do {
                record = try await jobsQueue.enqueue(record)
                await refreshJobs()
                run(job: record, descriptor: descriptor)
            } catch {
                surfaceError(error.localizedDescription)
            }
        }
        if !draft.reuseSeed {
            draft.seed = Int.random(in: 1...99_999)
        }
    }

    func run(job: ForgeJobRecord, descriptor: ForgeModelDescriptor) {
        cancellables[job.id]?.cancel()
        cancellables[job.id] = Task { [weak self] in
            guard let self else { return }
            await self.execute(job: job, descriptor: descriptor)
        }
    }

    func cancelJob(_ id: UUID) {
        cancellables[id]?.cancel()
        Task {
            _ = try? await jobsQueue.cancel(id: id)
            await resources.release(jobID: id)
            await refreshJobs()
        }
    }

    func retryJob(_ id: UUID) {
        Task {
            do {
                let job = try await jobsQueue.retry(id: id)
                await refreshJobs()
                if let modelID = job.modelID, let descriptor = registry.descriptor(id: modelID) {
                    run(job: job, descriptor: descriptor)
                }
            } catch {
                surfaceError(error.localizedDescription)
            }
        }
    }

    private func execute(job: ForgeJobRecord, descriptor: ForgeModelDescriptor) async {
        var current = job
        do {
            current = try await jobsQueue.transition(id: job.id, to: .resolvingModel)
            let required = descriptor.variants.first?.estimate.unifiedMemoryBytes ?? 0
            try await resources.admit(jobID: job.id, kind: job.kind, requiredBytes: required)
            current = try await jobsQueue.transition(id: job.id, to: .waitingForResources)
            current = try await jobsQueue.transition(id: job.id, to: .preparing)
            current = try await jobsQueue.transition(id: job.id, to: .running)
            await refreshJobs()
            let jobDir = ForgeStorage.tempDirectory(jobID: job.id)
            try ForgeStorage.ensureDirectory(jobDir)
            try ForgeDiskPreflight.ensureSpace(required: 50_000_000, at: jobDir)
            let resultURL: URL
            switch job.kind {
            case .imageGeneration:
                guard let provider = await runtime.imageProvider(id: descriptor.id) else {
                    throw ForgeError.providerUnavailable(descriptor.displayName)
                }
                try await provider.prepare()
                resultURL = try await consume(stream: provider.generate(request: imageRequest(job: job, directory: jobDir)), jobID: job.id)
            case .videoGeneration:
                guard let provider = await runtime.videoProvider(id: descriptor.id) else {
                    throw ForgeError.providerUnavailable(descriptor.displayName)
                }
                try await provider.prepare()
                resultURL = try await consume(stream: provider.generate(request: videoRequest(job: job, directory: jobDir)), jobID: job.id)
            case .audioGeneration:
                guard let provider = await runtime.audioProvider(id: descriptor.id) else {
                    throw ForgeError.providerUnavailable(descriptor.displayName)
                }
                try await provider.prepare()
                resultURL = try await consume(stream: provider.generate(request: audioRequest(job: job, directory: jobDir)), jobID: job.id)
            default:
                throw ForgeError.invalidInput(job.kind.rawValue)
            }
            current = try await jobsQueue.transition(id: job.id, to: .saving)
            let asset = try await ingest(resultURL, job: job, descriptor: descriptor)
            _ = try await jobsQueue.update(job.id) { record in
                record.resultAssetIDs = [asset.id]
                record.progress = 1
                record.stage = .completed
            }
            current = try await jobsQueue.transition(id: job.id, to: .succeeded)
            try? FileManager.default.removeItem(at: jobDir)
        } catch is CancellationError {
            _ = try? await jobsQueue.cancel(id: job.id)
        } catch let error as ForgeError {
            _ = try? await jobsQueue.update(job.id) { $0.errorDescription = error.localizedDescription }
            _ = try? await jobsQueue.transition(id: job.id, to: .failed)
            surfaceError(error.localizedDescription)
        } catch {
            _ = try? await jobsQueue.update(job.id) { $0.errorDescription = error.localizedDescription }
            _ = try? await jobsQueue.transition(id: job.id, to: .failed)
            surfaceError(error.localizedDescription)
        }
        await resources.release(jobID: job.id)
        await refreshJobs()
        refreshDiagnostics()
    }

    private func consume(stream: AsyncThrowingStream<ForgeGenerationEvent, Error>, jobID: UUID) async throws -> URL {
        var result: URL?
        for try await event in stream {
            try Task.checkCancellation()
            _ = try? await jobsQueue.update(jobID) { record in
                record.stage = event.stage
                if let progress = event.progress { record.progress = progress }
                record.logLines.append(event.status)
            }
            await refreshJobs()
            if let path = event.previewRelativePath {
                result = URL(fileURLWithPath: path)
            }
        }
        guard let result else { throw ForgeError.inferenceFailed("No output") }
        return result
    }

    private func imageRequest(job: ForgeJobRecord, directory: URL) -> ForgeImageGenerationRequest {
        let project = selectedProject
        return ForgeImageGenerationRequest(
            prompt: job.prompt ?? "",
            negativePrompt: draft.negativePrompt,
            seed: job.seed,
            width: project?.targetResolution.width ?? 1024,
            height: project?.targetResolution.height ?? 1024,
            parameters: job.parameters,
            referenceURLs: draft.referenceURLs,
            maskURL: nil,
            outputDirectory: directory
        )
    }

    private func videoRequest(job: ForgeJobRecord, directory: URL) -> ForgeVideoGenerationRequest {
        let project = selectedProject
        let seconds = job.parameters["duration"]?.doubleValue ?? 4
        let fps = job.parameters["fps"]?.doubleValue ?? project?.frameRate ?? 24
        return ForgeVideoGenerationRequest(
            prompt: job.prompt ?? "",
            negativePrompt: draft.negativePrompt,
            seed: job.seed,
            width: min(project?.targetResolution.width ?? 640, 640),
            height: min(project?.targetResolution.height ?? 360, 360),
            duration: ForgeRationalTime(seconds: seconds),
            frameRate: fps,
            parameters: job.parameters,
            startFrameURL: urlParameter(job.parameters["startFrame"]) ?? draft.referenceURLs.first,
            endFrameURL: urlParameter(job.parameters["endFrame"]) ?? draft.referenceURLs.dropFirst().first,
            audioConditionURL: urlParameter(job.parameters["controlVideo"]),
            outputDirectory: directory
        )
    }

    private func urlParameter(_ value: ForgeParameterValue?) -> URL? {
        guard let raw = value?.stringValue, !raw.isEmpty else { return nil }
        let url = URL(fileURLWithPath: raw)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func audioRequest(job: ForgeJobRecord, directory: URL) -> ForgeAudioGenerationRequest {
        let seconds = job.parameters["duration"]?.doubleValue ?? 4
        let lyrics: String?
        if case .text(let value) = job.parameters["lyrics"] { lyrics = value } else { lyrics = nil }
        let instrumental: Bool
        if case .boolean(let value) = job.parameters["instrumental"] { instrumental = value } else { instrumental = false }
        return ForgeAudioGenerationRequest(
            prompt: job.prompt ?? "",
            lyrics: lyrics,
            instrumental: instrumental,
            duration: ForgeRationalTime(seconds: seconds),
            seed: job.seed,
            parameters: job.parameters,
            outputDirectory: directory
        )
    }

    private func ingest(_ url: URL, job: ForgeJobRecord, descriptor: ForgeModelDescriptor) async throws -> ForgeAsset {
        guard var project = projects.first(where: { $0.id == job.projectID }) ?? selectedProject else {
            throw ForgeError.persistenceFailed("No project")
        }
        let folder: String
        switch job.kind {
        case .videoGeneration: folder = "Renders"
        case .audioGeneration: folder = "Assets"
        default: folder = "Assets"
        }
        let dest = ForgeStorage.projectDirectory(id: project.id)
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(url.lastPathComponent)
        try ForgeStorage.ensureDirectory(dest.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.moveItem(at: url, to: dest)
        var probed = try await ForgeMediaPipeline.probe(url: dest)
        switch job.kind {
        case .imageGeneration: probed.kind = .generatedImage
        case .videoGeneration: probed.kind = .generatedVideo
        case .audioGeneration: probed.kind = draft.modality == .soundEffect ? .soundEffect : (draft.modality == .voice ? .voice : .music)
        default: break
        }
        probed.relativePath = "\(folder)/\(dest.lastPathComponent)"
        probed.provenance = ForgeProvenance(
            modelID: descriptor.id,
            modelVariant: descriptor.variants.first?.id,
            seed: job.seed,
            prompt: job.prompt,
            parameters: job.parameters,
            providerID: descriptor.id,
            runtimeKind: descriptor.runtimeKind.rawValue,
            jobID: job.id
        )
        if let hash = try? await ForgeMediaPipeline.hashFile(url: dest) {
            probed.contentHash = hash
        }
        project.upsertAsset(probed)
        if let shotID = job.shotID, let index = project.auteur.shots.firstIndex(where: { $0.id == shotID }) {
            project.auteur.shots[index].outputAssetID = probed.id
            project.auteur.shots[index].activeVersionID = probed.id
            if !project.auteur.shots[index].versionIDs.contains(probed.id) {
                project.auteur.shots[index].versionIDs.append(probed.id)
            }
            project.auteur.shots[index].status = .succeeded
        }
        project.generationHistory.insert(
            ForgeGenerationHistoryEntry(
                modality: draft.modality,
                modelID: descriptor.id,
                prompt: job.prompt ?? "",
                parameters: job.parameters,
                seed: job.seed,
                resultAssetID: probed.id,
                jobID: job.id
            ),
            at: 0
        )
        persist(project)
        selectedAssetID = probed.id
        return probed
    }

    func importMedia(urls: [URL]) {
        guard var project = selectedProject else { return }
        Task {
            var updated = project
            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                do {
                    var asset = try await ForgeMediaPipeline.probe(url: url)
                    asset.bookmarkData = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
                    asset.kind = asset.kind == .audio && updated.projectType == .musicVideo ? .music : asset.kind
                    if asset.kind.isAudio && updated.timeline.soundtrackAssetID == nil && updated.projectType == .musicVideo {
                        updated.timeline.soundtrackAssetID = asset.id
                    }
                    updated.upsertAsset(asset)
                } catch {
                    lastError = L10n.forgeUnsupportedFormat
                }
            }
            persist(updated)
        }
    }

    func enhancePrompt() {
        guard let modelID = installedPlannerModelID() else {
            alertMessage = L10n.forgeErrorModelNotInstalled(L10n.forgeModalityLanguage)
            return
        }
        let original = draft.prompt
        let descriptor = selectedDescriptor
        Task {
            do {
                let provider = ForgeCitadelLLMProvider(modelID: modelID)
                let enhanced = try await provider.complete(
                    system: "Rewrite the user prompt for a local generative model. Preserve intent. Return only the enhanced prompt.",
                    user: "Model: \(descriptor?.displayName ?? "unknown")\nPrompt:\n\(original)"
                )
                draft.enhancedPrompt = enhanced.trimmingCharacters(in: .whitespacesAndNewlines)
                draft.showEnhanced = true
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func addAssetToTimeline(_ asset: ForgeAsset) {
        mutateProject { project in
            let duration = asset.duration ?? ForgeRationalTime(seconds: 4)
            let start = project.timeline.clips.map(\.range.end.seconds).max().map { ForgeRationalTime(seconds: $0) } ?? .zero
            project.timeline.clips.append(
                ForgeTimelineClip(
                    assetID: asset.id,
                    range: ForgeTimeRange(start: start, duration: duration),
                    lane: asset.kind.isAudio ? .audio : .video
                )
            )
        }
    }

    func reveal(asset: ForgeAsset) {
        Task {
            if let project = selectedProject, let url = await store.fileURL(for: asset, in: project) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
    }

    func deleteAsset(_ asset: ForgeAsset) {
        mutateProject { project in
            project.removeAsset(id: asset.id)
            project.timeline.clips.removeAll { $0.assetID == asset.id }
        }
        if selectedAssetID == asset.id { selectedAssetID = nil }
    }

    func installModel(_ descriptor: ForgeModelDescriptor, variant: ForgeModelVariant? = nil) {
        installFailure = nil
        let repo = variant?.huggingFaceRepoID ?? descriptor.huggingFaceRepoID
        guard descriptor.offersInstall || variant?.huggingFaceRepoID != nil, let repo, !repo.isEmpty else {
            alertMessage = L10n.forgeInstallNoPublicWeights
            return
        }
        installer.installLLM(repoID: repo, expectedBytes: (variant ?? descriptor.variants.first)?.estimate.downloadBytes ?? 0)
        if descriptor.id == ForgeModelCatalog.ltx23.id,
           ForgeMLXPythonRuntime.localLTXTextEncoderPath() == nil {
            pendingCompanionRepoID = ForgeMLXPythonRuntime.ltxTextEncoderRepoID
            pendingCompanionExpectedBytes = ForgeMLXPythonRuntime.ltxTextEncoderDownloadBytes
        }
        objectWillChange.send()
    }

    func startPendingCompanionInstallIfNeeded() {
        let library = CoworkMLXModelLibrary.shared
        guard library.downloadError == nil else {
            pendingCompanionRepoID = nil
            pendingCompanionExpectedBytes = 0
            return
        }
        guard let companion = pendingCompanionRepoID else { return }
        guard CoworkMLXHubCache.isRepoComplete(ForgeMLXPythonRuntime.ltxRepoID) else { return }
        pendingCompanionRepoID = nil
        let expected = pendingCompanionExpectedBytes
        pendingCompanionExpectedBytes = 0
        if CoworkMLXHubCache.isRepoComplete(companion) { return }
        installer.installLLM(repoID: companion, expectedBytes: expected)
    }

    func removeModel(_ descriptor: ForgeModelDescriptor) {
        if let repo = descriptor.huggingFaceRepoID {
            do { try installer.removeLLM(repoID: repo) }
            catch { lastError = error.localizedDescription }
            Task { await refreshAvailability() }
        }
    }
}
