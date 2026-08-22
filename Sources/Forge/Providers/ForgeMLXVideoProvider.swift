#if CITADEL_MLX_NATIVE
import Foundation

/// On-device LTX-2.3 text-to-video via the PocketAI MLX 4-bit checkpoint and
/// its bundled `pocketai-ltx-video` CLI (Python MLX, Apple Silicon).
final class ForgeMLXVideoProvider: ForgeVideoProvider, @unchecked Sendable {
    let modelID: String

    init(modelID: String = ForgeModelCatalog.ltx23.id) {
        self.modelID = modelID
    }

    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(
            id: modelID,
            displayName: ForgeModelCatalog.ltx23.displayName,
            privacy: .local,
            runtimeKind: .managedExternalMLX
        )
    }

    func availability() async -> ForgeProviderAvailability {
        let installed = CoworkMLXHubCache.isRepoComplete(ForgeMLXPythonRuntime.ltxRepoID)
        let profile = ForgeHardwareProfile.current()
        let apple = profile.isAppleSilicon
        let estimate = ForgeModelCatalog.ltx23.variants.first?.estimate
            ?? ForgeModelResourceEstimate(unifiedMemoryBytes: 24 * 1_073_741_824, downloadBytes: 20_500_000_000, isEstimate: true)
        let compat = profile.compatibility(for: estimate)
        let reason: String?
        if !apple {
            reason = L10n.forgeErrorIncompatibleHardware(descriptor.displayName)
        } else if !installed {
            reason = L10n.forgeErrorModelNotInstalled(descriptor.displayName)
        } else if compat == .constrained {
            reason = L10n.forgeHeavyWorkloadWarning(descriptor.displayName, ForgeModelCatalog.ltx23.variants.first?.resourceSummary ?? "")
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
        try await Task.detached {
            guard let modelPath = CoworkMLXHubCache.localModelPath(forRepoID: ForgeMLXPythonRuntime.ltxRepoID) else {
                throw ForgeError.modelNotInstalled(ForgeModelCatalog.ltx23.displayName)
            }
            try await ForgeMLXPythonRuntime.ensureLTXRuntime(modelDirectory: URL(fileURLWithPath: modelPath))
        }.value
    }

    func unload() async {}

    func generate(request: ForgeVideoGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task.detached { [weak self] in
                guard let self else { return }
                do {
                    try Task.checkCancellation()
                    continuation.yield(ForgeGenerationEvent(stage: .preparingModel, progress: 0.05, status: L10n.forgeJobPreparing))
                    try await self.prepare()
                    try Task.checkCancellation()
                    continuation.yield(ForgeGenerationEvent(stage: .loadingWeights, progress: 0.2, status: L10n.forgeJobPreparing))
                    let url = try self.runGeneration(request: request) { progress, status, stage in
                        continuation.yield(ForgeGenerationEvent(stage: stage, progress: progress, status: status))
                    }
                    continuation.yield(
                        ForgeGenerationEvent(
                            stage: .completed,
                            progress: 1,
                            status: L10n.forgeJobSucceeded,
                            previewRelativePath: url.path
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

    private func runGeneration(
        request: ForgeVideoGenerationRequest,
        progress: (Double, String, ForgeGenerationStage) -> Void
    ) throws -> URL {
        guard let modelPath = CoworkMLXHubCache.localModelPath(forRepoID: ForgeMLXPythonRuntime.ltxRepoID) else {
            throw ForgeError.modelNotInstalled(descriptor.displayName)
        }
        let cli = try ForgeMLXPythonRuntime.pocketaiCLI()
        try FileManager.default.createDirectory(at: request.outputDirectory, withIntermediateDirectories: true)
        let output = request.outputDirectory.appendingPathComponent("video-\(UUID().uuidString).mp4")
        let size = Self.alignedSize(width: request.width, height: request.height)
        let frames = Self.frameCount(duration: request.duration.seconds, fps: request.frameRate)
        var arguments = [
            "generate",
            "--model", modelPath,
            "--distilled",
            "--prompt", request.prompt,
            "--height", String(size.height),
            "--width", String(size.width),
            "--frames", String(frames),
            "--frame-rate", String(Int(request.frameRate.rounded())),
            "--stage1-steps", "8",
            "--stage2-steps", "3",
            "--low-ram",
            "--output", output.path
        ]
        if let encoder = ForgeMLXPythonRuntime.localLTXTextEncoderPath() {
            arguments += ["--gemma", encoder]
        } else {
            arguments += ["--gemma", ForgeMLXPythonRuntime.ltxTextEncoderRepoID]
        }
        if let seed = request.seed {
            arguments += ["--seed", String(seed)]
        }
        progress(0.35, L10n.forgeJobRunning, .generating)
        _ = try ForgeMLXPythonRuntime.runCapturing(
            executable: cli,
            arguments: arguments,
            currentDirectory: URL(fileURLWithPath: modelPath)
        )
        guard FileManager.default.fileExists(atPath: output.path) else {
            throw ForgeError.inferenceFailed("no video written")
        }
        progress(0.95, L10n.forgeJobSaving, .decoding)
        return output
    }

    private static func alignedSize(width: Int, height: Int) -> (width: Int, height: Int) {
        func edge(_ value: Int) -> Int {
            let clamped = min(768, max(256, value))
            return max(32, (clamped / 32) * 32)
        }
        return (edge(width), edge(height))
    }

    private static func frameCount(duration: Double, fps: Double) -> Int {
        ForgeVideoTiming.frameCount(
            duration: duration,
            fps: fps,
            minFrames: ForgeVideoTiming.mlxServeMinFrames,
            maxFrames: ForgeVideoTiming.ltx23MaxFrames
        )
    }
}
#endif
