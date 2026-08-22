#if CITADEL_MLX_NATIVE
import Foundation
import Hub
import MLX
import StableDiffusion

enum ForgeMLXHub {
    static func hubApi() -> HubApi {
        HubApi(
            downloadBase: CoworkMLXHubCache.citadelHubApiDirectory(),
            hfToken: CoworkHuggingFaceTokenStore.resolvedToken()
        )
    }
}

/// On-device image generation via mlx-swift-examples `StableDiffusion` (SDXL Turbo).
final class ForgeMLXImageProvider: ForgeImageProvider, @unchecked Sendable {
    let modelID: String
    private let lock = NSLock()
    private var textGenerator: (any TextToImageGenerator)?

    init(modelID: String = ForgeModelCatalog.sdxlTurbo.id) {
        self.modelID = modelID
    }

    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(
            id: modelID,
            displayName: ForgeModelCatalog.sdxlTurbo.displayName,
            privacy: .local,
            runtimeKind: .nativeMLXMedia
        )
    }

    func availability() async -> ForgeProviderAvailability {
        let installed = CoworkMLXHubCache.isRepoComplete(Self.repoID)
        return ForgeProviderAvailability(
            installed: installed,
            runtimeSupported: true,
            hardwareCompatible: true,
            reason: installed ? nil : L10n.forgeErrorModelNotInstalled(descriptor.displayName)
        )
    }

    func prepare() async throws {
        let hub = ForgeMLXHub.hubApi()
        if CoworkMLXHubCache.isRepoComplete(Self.repoID) {
            try CoworkMLXHubCache.materializeHubApiLayout(forRepoID: Self.repoID)
        } else {
            try await Self.configuration.download(hub: hub) { _ in }
        }
        _ = try loadGenerator(hub: hub)
    }

    func unload() async {
        lock.lock()
        textGenerator = nil
        lock.unlock()
    }

    func generate(request: ForgeImageGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error> {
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
        request: ForgeImageGenerationRequest,
        progress: (Double, String, ForgeGenerationStage) -> Void
    ) throws -> URL {
        let hub = ForgeMLXHub.hubApi()
        let generator = try loadGenerator(hub: hub)
        generator.ensureLoaded()
        var parameters = Self.configuration.defaultParameters()
        parameters.prompt = request.prompt
        parameters.negativePrompt = request.negativePrompt ?? ""
        parameters.imageCount = 1
        parameters.latentSize = Self.latentSize(width: request.width, height: request.height)
        if let seed = request.seed {
            parameters.seed = UInt64(UInt64(bitPattern: Int64(seed)))
        }
        if case .integer(let steps) = request.parameters["steps"] {
            parameters.steps = max(1, steps)
        }
        if case .decimal(let guidance) = request.parameters["guidance"] {
            parameters.cfgWeight = Float(guidance)
        }

        progress(0.35, L10n.forgeJobRunning, .encodingPrompt)
        let latents: DenoiseIterator
        if let reference = request.referenceURLs.first,
           let imageGenerator = generator as? (any ImageToImageGenerator) {
            let image = try Image(url: reference, maximumEdge: Self.maxPixelEdge)
            let input = (image.data.asType(.float32) / 255) * 2 - 1
            latents = imageGenerator.generateLatents(image: input, parameters: parameters, strength: 0.75)
        } else {
            latents = generator.generateLatents(parameters: parameters)
        }

        progress(0.45, L10n.forgeJobRunning, .generating)
        var lastXt: MLXArray?
        let total = max(1, parameters.steps)
        var step = 0
        for xt in latents {
            try Task.checkCancellation()
            eval(xt)
            lastXt = xt
            step += 1
            let fraction = 0.45 + 0.4 * (Double(step) / Double(total))
            progress(min(0.85, fraction), L10n.forgeJobRunning, .generating)
        }
        guard let lastXt else {
            throw ForgeError.inferenceFailed("empty latents")
        }

        progress(0.9, L10n.forgeJobSaving, .decoding)
        let decoded = generator.decode(xt: lastXt)
        eval(decoded)
        let pixels = (decoded[0] * 255).asType(.uint8)
        let url = request.outputDirectory.appendingPathComponent("image-\(UUID().uuidString).png")
        try FileManager.default.createDirectory(at: request.outputDirectory, withIntermediateDirectories: true)
        try Image(pixels).save(url: url)
        return url
    }

    private func loadGenerator(hub: HubApi) throws -> any TextToImageGenerator {
        lock.lock()
        if let textGenerator {
            lock.unlock()
            return textGenerator
        }
        lock.unlock()
        guard let generator = try Self.configuration.textToImageGenerator(
            hub: hub,
            configuration: LoadConfiguration(float16: true, quantize: false)
        ) else {
            throw ForgeError.runtimeUnavailable(descriptor.displayName)
        }
        lock.lock()
        textGenerator = generator
        lock.unlock()
        return generator
    }

    private static let repoID = "stabilityai/sdxl-turbo"
    private static let configuration = StableDiffusionConfiguration.presetSDXLTurbo
    private static let maxPixelEdge = 1024

    private static func latentSize(width: Int, height: Int) -> [Int] {
        func edge(_ value: Int) -> Int {
            let clamped = min(maxPixelEdge, max(512, value))
            return max(64, (clamped / 64) * 64)
        }
        return [edge(height) / 8, edge(width) / 8]
    }
}
#endif
