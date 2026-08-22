import CoreGraphics
import Foundation

struct ForgeCitadelLLMProvider: ForgePlanningBackend {
    var modelID: String

    func complete(system: String, user: String) async throws -> String {
        #if CITADEL_MLX_NATIVE
        try await CoworkMLXNativeRuntime.shared.complete(
            system: system,
            user: user,
            numCtx: 4096,
            modelID: modelID,
            maxTokens: 2048
        )
        #else
        throw ForgeError.runtimeUnavailable(modelID)
        #endif
    }
}

struct ForgeDemoImageProvider: ForgeImageProvider {
    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(id: "forge.demo.image", displayName: "Forge Demo Image", privacy: .local, runtimeKind: .demo)
    }

    func availability() async -> ForgeProviderAvailability {
        ForgeProviderAvailability(installed: true, runtimeSupported: ForgeRuntimeFlags.allowDemoProviders, hardwareCompatible: true, reason: nil)
    }

    func prepare() async throws {}
    func unload() async {}

    func generate(request: ForgeImageGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    continuation.yield(ForgeGenerationEvent(stage: .preparingModel, progress: 0.1, status: L10n.forgeJobPreparing))
                    try Task.checkCancellation()
                    continuation.yield(ForgeGenerationEvent(stage: .generating, progress: 0.5, status: L10n.forgeJobRunning))
                    let hue = abs(request.prompt.hashValue % 360)
                    let color = Self.color(fromHue: hue)
                    let url = request.outputDirectory.appendingPathComponent("image-\(UUID().uuidString).png")
                    try ForgeMediaPipeline.writeSolidPNG(
                        width: request.width,
                        height: request.height,
                        color: color,
                        to: url
                    )
                    continuation.yield(ForgeGenerationEvent(stage: .completed, progress: 1, status: L10n.forgeJobSucceeded, previewRelativePath: url.path))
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

    private static func color(fromHue hue: Int) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
        let t = CGFloat(hue) / 360
        return (0.25 + 0.45 * t, 0.28, 0.42 + 0.2 * (1 - t), 1)
    }
}

struct ForgeDemoVideoProvider: ForgeVideoProvider {
    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(id: "forge.demo.video", displayName: "Forge Demo Video", privacy: .local, runtimeKind: .demo)
    }

    func availability() async -> ForgeProviderAvailability {
        ForgeProviderAvailability(installed: true, runtimeSupported: ForgeRuntimeFlags.allowDemoProviders, hardwareCompatible: true, reason: nil)
    }

    func prepare() async throws {}
    func unload() async {}

    func generate(request: ForgeVideoGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    continuation.yield(ForgeGenerationEvent(stage: .preparingModel, progress: 0.1, status: L10n.forgeJobPreparing))
                    try Task.checkCancellation()
                    continuation.yield(ForgeGenerationEvent(stage: .generating, progress: 0.45, status: L10n.forgeJobRunning))
                    let url = request.outputDirectory.appendingPathComponent("video-\(UUID().uuidString).mp4")
                    let hue = abs(request.prompt.hashValue % 360)
                    let t = CGFloat(hue) / 360
                    try await ForgeMediaPipeline.writeSilentVideo(
                        duration: max(0.5, request.duration.seconds),
                        size: CGSize(width: request.width, height: request.height),
                        fps: request.frameRate,
                        color: (0.18 + 0.3 * t, 0.22, 0.28 + 0.2 * (1 - t)),
                        to: url
                    )
                    continuation.yield(ForgeGenerationEvent(stage: .completed, progress: 1, status: L10n.forgeJobSucceeded, previewRelativePath: url.path))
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

struct ForgeDemoAudioProvider: ForgeAudioProvider {
    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(id: "forge.demo.audio", displayName: "Forge Demo Audio", privacy: .local, runtimeKind: .demo)
    }

    func availability() async -> ForgeProviderAvailability {
        ForgeProviderAvailability(installed: true, runtimeSupported: ForgeRuntimeFlags.allowDemoProviders, hardwareCompatible: true, reason: nil)
    }

    func prepare() async throws {}
    func unload() async {}

    func generate(request: ForgeAudioGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    continuation.yield(ForgeGenerationEvent(stage: .generating, progress: 0.4, status: L10n.forgeJobRunning))
                    try Task.checkCancellation()
                    let url = request.outputDirectory.appendingPathComponent("audio-\(UUID().uuidString).wav")
                    let freq = 180.0 + Double(abs(request.prompt.hashValue % 220))
                    try ForgeMediaPipeline.writeToneWAV(
                        duration: max(0.5, request.duration.seconds),
                        frequency: freq,
                        to: url
                    )
                    continuation.yield(ForgeGenerationEvent(stage: .completed, progress: 1, status: L10n.forgeJobSucceeded, previewRelativePath: url.path))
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

enum ForgeProviderFactory {
    /// Native Swift MLX (SDXL) and managed external MLX (mlx-serve / isolated Python).
    static func bootstrap(runtime: ForgeRuntimeManager) async {
        #if CITADEL_MLX_NATIVE
        await runtime.register(image: ForgeMLXImageProvider())
        await runtime.register(video: ForgeMLXVideoProvider())
        await runtime.register(video: ForgeMLXServeVideoProvider(model: ForgeModelCatalog.ltx25))
        await runtime.register(video: ForgeMLXServeVideoProvider(model: ForgeModelCatalog.h3))
        await runtime.register(audio: ForgeMLXServeAudioProvider(model: ForgeModelCatalog.minimaxMusic))
        await runtime.register(audio: ForgeMLXServeAudioProvider(model: ForgeModelCatalog.aceStep))
        await runtime.register(relipsync: ForgeMuseTalkRelipsyncProvider())
        #endif
        if ForgeRuntimeFlags.allowDemoProviders {
            await runtime.register(image: ForgeDemoImageProvider())
            await runtime.register(video: ForgeDemoVideoProvider())
            await runtime.register(audio: ForgeDemoAudioProvider())
        }
    }
}

struct ForgeUnavailableMediaProvider: ForgeInferenceProvider {
    var descriptor: ForgeProviderDescriptor
    func availability() async -> ForgeProviderAvailability {
        ForgeProviderAvailability(
            installed: false,
            runtimeSupported: false,
            hardwareCompatible: true,
            reason: L10n.forgeRuntimePendingAdapter
        )
    }
    func prepare() async throws {
        throw ForgeError.runtimeUnavailable(descriptor.displayName)
    }
    func unload() async {}
}
