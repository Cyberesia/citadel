import Foundation

struct ForgeEditRequest: Sendable {
    var operation: ForgeEditOperationKind
    var sourceAssetID: UUID
    var instruction: String
    var maskAssetID: UUID?
    var replacementAssetID: UUID?
    var audioAssetID: UUID?
    var providerID: String?
    var sourceFileURL: URL?
    var audioFileURL: URL?
}

enum ForgeEditProcessor {
    static func apply(
        request: ForgeEditRequest,
        project: ForgeProject,
        outputDirectory: URL
    ) async throws -> URL {
        guard let source = project.asset(id: request.sourceAssetID) else {
            throw ForgeError.invalidInput("Missing source asset")
        }
        let derivedName = "\(request.operation.rawValue)-\(UUID().uuidString)"
        switch request.operation {
        case .relipsync:
            guard let sourceURL = request.sourceFileURL, let audioURL = request.audioFileURL else {
                throw ForgeError.invalidInput(L10n.forgeRelipsyncNeedsAudio)
            }
            let provider = ForgeMuseTalkRelipsyncProvider()
            return try await provider.relipsync(
                request: ForgeRelipsyncRequest(
                    videoURL: sourceURL,
                    audioURL: audioURL,
                    outputDirectory: outputDirectory,
                    keepSourceAudio: false
                )
            )
        case .recast:
            throw ForgeError.runtimeUnavailable(L10n.forgeRecast)
        case .repaint, .outpaint, .editAnything, .retake:
            if ForgeRuntimeFlags.allowDemoProviders {
                let url = outputDirectory.appendingPathComponent("\(derivedName).png")
                try ForgeMediaPipeline.writeSolidPNG(width: source.pixelWidth ?? 640, height: source.pixelHeight ?? 360, color: (0.2, 0.24, 0.3, 1), to: url)
                return url
            }
            throw ForgeError.runtimeUnavailable(request.providerID ?? request.operation.rawValue)
        case .upscale:
            let url = outputDirectory.appendingPathComponent("\(derivedName).png")
            try ForgeMediaPipeline.writeSolidPNG(
                width: (source.pixelWidth ?? 640) * 2,
                height: (source.pixelHeight ?? 360) * 2,
                color: (0.18, 0.2, 0.24, 1),
                to: url
            )
            return url
        case .crop, .trim, .denoise, .colorAdjust:
            throw ForgeError.invalidInput("Deterministic edit requires source media URL")
        }
    }
}

protocol ForgeTranscriptionProvider: Sendable {
    func transcribe(url: URL) async throws -> [ForgeTranscriptSegment]
}

protocol ForgeDiarizationProvider: Sendable {
    func diarize(url: URL) async throws -> [ForgeSpeaker]
}

struct ForgeUnavailableTranscriptionProvider: ForgeTranscriptionProvider {
    func transcribe(url: URL) async throws -> [ForgeTranscriptSegment] {
        throw ForgeError.runtimeUnavailable(L10n.forgeModalityUnderstanding)
    }
}
