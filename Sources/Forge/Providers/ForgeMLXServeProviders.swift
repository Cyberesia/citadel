#if CITADEL_MLX_NATIVE
import Foundation

/// Video generation through the managed mlx-serve Zig runtime (LTX-2.5, H3).
final class ForgeMLXServeVideoProvider: ForgeVideoProvider, @unchecked Sendable {
    let model: ForgeModelDescriptor

    init(model: ForgeModelDescriptor) {
        self.model = model
    }

    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(
            id: model.id,
            displayName: model.displayName,
            privacy: .local,
            runtimeKind: .managedExternalMLX
        )
    }

    func availability() async -> ForgeProviderAvailability {
        let installed = model.isInstalledOnDisk
        let estimate = model.variants.first?.estimate ?? ForgeModelResourceEstimate(unifiedMemoryBytes: 0, downloadBytes: 0, isEstimate: true)
        let profile = ForgeHardwareProfile.current()
        let apple = profile.isAppleSilicon
        let compat = profile.compatibility(for: estimate)
        let reason: String?
        if !apple {
            reason = L10n.forgeErrorIncompatibleHardware(model.displayName)
        } else if !installed {
            reason = L10n.forgeErrorModelNotInstalled(model.displayName)
        } else if compat == .constrained {
            reason = L10n.forgeHeavyWorkloadWarning(model.displayName, variantSummary(model.variants.first))
        } else {
            reason = nil
        }
        return ForgeProviderAvailability(
            installed: installed,
            runtimeSupported: apple,
            hardwareCompatible: apple,
            reason: reason
        )
    }

    func prepare() async throws {
        guard let repo = model.installedHuggingFaceRepoID,
              let path = CoworkMLXHubCache.localModelPath(forRepoID: repo) else {
            throw ForgeError.modelNotInstalled(model.displayName)
        }
        try await ForgeMLXServeRuntime.shared.ensureServing(modelPath: path)
    }

    func unload() async {
        await ForgeMLXServeRuntime.shared.stop()
    }

    func generate(request: ForgeVideoGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task.detached { [model] in
                do {
                    continuation.yield(ForgeGenerationEvent(stage: .preparingModel, progress: 0.08, status: L10n.forgeJobPreparing))
                    try await ForgeMLXServeRuntime.shared.ensureBinary()
                    continuation.yield(ForgeGenerationEvent(stage: .loadingWeights, progress: 0.2, status: L10n.forgeJobPreparing))
                    guard let repo = model.installedHuggingFaceRepoID,
                          let path = CoworkMLXHubCache.localModelPath(forRepoID: repo) else {
                        throw ForgeError.modelNotInstalled(model.displayName)
                    }
                    try await ForgeMLXServeRuntime.shared.ensureServing(modelPath: path)
                    try Task.checkCancellation()
                    continuation.yield(ForgeGenerationEvent(stage: .generating, progress: 0.35, status: L10n.forgeJobRunning))
                    try FileManager.default.createDirectory(at: request.outputDirectory, withIntermediateDirectories: true)
                    let output = request.outputDirectory.appendingPathComponent("video-\(UUID().uuidString).mp4")
                    let width = aligned(request.width)
                    let height = aligned(request.height)
                    let frames = ForgeVideoTiming.frameCount(
                        duration: request.duration.seconds,
                        fps: request.frameRate,
                        minFrames: ForgeVideoTiming.mlxServeMinFrames,
                        maxFrames: ForgeVideoTiming.mlxServeMaxFrames
                    )
                    let turbo = model.variants.first(where: { $0.huggingFaceRepoID == repo })?.turboAvailable
                        ?? model.variants.contains(where: { $0.turboAvailable })
                    try await ForgeMLXServeRuntime.shared.generateVideo(
                        prompt: request.prompt,
                        width: width,
                        height: height,
                        frames: frames,
                        steps: turbo ? 4 : 8,
                        seed: request.seed,
                        turbo: turbo,
                        output: output
                    )
                    continuation.yield(
                        ForgeGenerationEvent(
                            stage: .completed,
                            progress: 1,
                            status: L10n.forgeJobSucceeded,
                            previewRelativePath: output.path
                        )
                    )
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: ForgeError.cancelled)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func variantSummary(_ variant: ForgeModelVariant?) -> String {
        guard let variant else { return "" }
        var parts: [String] = []
        if let q = variant.quantization { parts.append(q) }
        if let pipeline = variant.pipeline { parts.append(pipeline) }
        if variant.turboAvailable { parts.append("Turbo") }
        if let gb = variant.recommendedMemoryGB { parts.append("\(gb)+ GB") }
        return parts.joined(separator: " · ")
    }
}

private func aligned(_ value: Int) -> Int {
    max(256, (min(1280, value) / 32) * 32)
}


final class ForgeMLXServeAudioProvider: ForgeAudioProvider, @unchecked Sendable {
    let model: ForgeModelDescriptor

    init(model: ForgeModelDescriptor) {
        self.model = model
    }

    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(
            id: model.id,
            displayName: model.displayName,
            privacy: .local,
            runtimeKind: .managedExternalMLX
        )
    }

    func availability() async -> ForgeProviderAvailability {
        let installed = model.isInstalledOnDisk
        let estimate = model.variants.first?.estimate ?? ForgeModelResourceEstimate(unifiedMemoryBytes: 0, downloadBytes: 0, isEstimate: true)
        let profile = ForgeHardwareProfile.current()
        let apple = profile.isAppleSilicon
        let compat = profile.compatibility(for: estimate)
        return ForgeProviderAvailability(
            installed: installed,
            runtimeSupported: apple,
            hardwareCompatible: apple,
            reason: installed
                ? (compat == .constrained ? L10n.forgeHeavyWorkloadWarning(model.displayName, model.variants.first?.resourceSummary ?? "") : nil)
                : L10n.forgeErrorModelNotInstalled(model.displayName)
        )
    }

    func prepare() async throws {
        guard let repo = model.installedHuggingFaceRepoID,
              let path = CoworkMLXHubCache.localModelPath(forRepoID: repo) else {
            throw ForgeError.modelNotInstalled(model.displayName)
        }
        try await ForgeMLXServeRuntime.shared.ensureServing(modelPath: path)
    }

    func unload() async {}

    func generate(request: ForgeAudioGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task.detached { [model] in
                do {
                    continuation.yield(ForgeGenerationEvent(stage: .preparingModel, progress: 0.1, status: L10n.forgeJobPreparing))
                    guard let repo = model.installedHuggingFaceRepoID,
                          let path = CoworkMLXHubCache.localModelPath(forRepoID: repo) else {
                        throw ForgeError.modelNotInstalled(model.displayName)
                    }
                    try await ForgeMLXServeRuntime.shared.ensureServing(modelPath: path)
                    continuation.yield(ForgeGenerationEvent(stage: .generating, progress: 0.4, status: L10n.forgeJobRunning))
                    try FileManager.default.createDirectory(at: request.outputDirectory, withIntermediateDirectories: true)
                    let output = request.outputDirectory.appendingPathComponent("audio-\(UUID().uuidString).wav")
                    let lyrics = request.lyrics?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if model.family == .minimaxMusic, lyrics.isEmpty {
                        throw ForgeError.invalidInput(L10n.forgeParamLyrics)
                    }
                    try await ForgeMLXServeRuntime.shared.generateMusic(
                        prompt: request.prompt,
                        lyrics: lyrics,
                        durationSeconds: Int(request.duration.seconds.rounded()),
                        output: output
                    )
                    continuation.yield(
                        ForgeGenerationEvent(
                            stage: .completed,
                            progress: 1,
                            status: L10n.forgeJobSucceeded,
                            previewRelativePath: output.path
                        )
                    )
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: ForgeError.cancelled)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
#endif
