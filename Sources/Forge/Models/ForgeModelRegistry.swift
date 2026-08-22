import Foundation

enum ForgeModality: String, Codable, CaseIterable, Sendable, Identifiable {
    case image
    case video
    case music
    case voice
    case soundEffect
    case language
    case understanding

    var id: String { rawValue }

    var label: String {
        switch self {
        case .image: return L10n.forgeModalityImage
        case .video: return L10n.forgeModalityVideo
        case .music: return L10n.forgeModalityMusic
        case .voice: return L10n.forgeModalityVoice
        case .soundEffect: return L10n.forgeModalitySFX
        case .language: return L10n.forgeModalityLanguage
        case .understanding: return L10n.forgeModalityUnderstanding
        }
    }
}

enum ForgeModelCapability: String, Codable, CaseIterable, Sendable {
    case textToImage
    case imageToImage
    case imageEdit
    case inpaint
    case outpaint
    case identityReference
    case textToVideo
    case imageToVideo
    case firstLastFrame
    case videoToVideo
    case controlVideo
    case referenceVideo
    case frameInjection
    case sequenceContinuation
    case audioDrivenVideo
    case nativeSynchronizedAudio
    case textToMusic
    case lyricsToMusic
    case audioContinuation
    case textToSpeech
    case voiceReference
    case voiceConversion
    case soundEffect
    case segmentation
    case repaint
    case recast
    case lipSync
    case transcription
    case diarization
    case visionUnderstanding
    case languagePlanning
    case promptEnhancement
    case subjectRecast
    case upscale
}

enum ForgeModelFamily: String, Codable, Sendable {
    case ltx
    case h3
    case wan
    case hunyuan
    case flux
    case sdxl
    case qwenImage
    case krea
    case minimaxMusic
    case aceStep
    case mmAudio
    case qwenTTS
    case museTalk
    case sam
    case seedVC
    case citadelLLM
    case demo
    case generic
}

enum ForgeModelRuntimeKind: String, Codable, Sendable {
    case citadelMLXLLM
    case nativeMLXMedia
    case nativeSwiftMLX
    case managedExternalMLX
    case externalProcess
    case demo
    case unavailable
}

enum ForgeMLXBackend: String, Codable, Sendable {
    case citadelSwift
    case mlxServe
    case managedPython
    case none
}

enum ForgeCatalogSection: String, Codable, Sendable, CaseIterable {
    case video
    case image
    case music
    case voice
    case postProduction
    case language

    var label: String {
        switch self {
        case .video: return L10n.forgeModalityVideo
        case .image: return L10n.forgeModalityImage
        case .music: return L10n.forgeModalityMusic
        case .voice: return L10n.forgeCatalogVoice
        case .postProduction: return L10n.forgeCatalogPostProduction
        case .language: return L10n.forgeModalityLanguage
        }
    }
}

enum ForgeModelInstallationState: String, Codable, Sendable {
    case notInstalled
    case queued
    case downloading
    case verifying
    case ready
    case updateAvailable
    case removing
    case unavailable
    case error
    case runtimeUnavailable
    case unsupportedHardware

    var label: String {
        switch self {
        case .notInstalled: return L10n.forgeInstallNotInstalled
        case .queued: return L10n.forgeInstallQueued
        case .downloading: return L10n.forgeInstallDownloading
        case .verifying: return L10n.forgeInstallVerifying
        case .ready: return L10n.forgeReady
        case .updateAvailable: return L10n.forgeInstallUpdateAvailable
        case .removing: return L10n.forgeInstallRemoving
        case .unavailable: return L10n.forgeInstallUnavailable
        case .error: return L10n.forgeInstallError
        case .runtimeUnavailable: return L10n.forgeRuntimeUnavailable
        case .unsupportedHardware: return L10n.forgeUnsupported
        }
    }
}

enum ForgeCommercialUseStatus: String, Codable, Sendable {
    case unknown
    case permitted
    case restricted
    case reviewRequired
}

struct ForgeModelLicense: Codable, Hashable, Sendable {
    var licenseName: String
    var licenseURL: String? = nil
    var requiresAcceptance: Bool
    var sourceURL: String? = nil
    var commercialUseStatus: ForgeCommercialUseStatus
    var notes: String? = nil

    var hasOpenableURL: Bool {
        URL(string: licenseURL ?? "") != nil || URL(string: sourceURL ?? "") != nil
    }

    static let reviewRequired = ForgeModelLicense(
        licenseName: L10n.forgeReviewModelLicense,
        requiresAcceptance: true,
        commercialUseStatus: .reviewRequired
    )

    static func review(sourceURL: String, licenseURL: String? = nil) -> ForgeModelLicense {
        ForgeModelLicense(
            licenseName: L10n.forgeReviewModelLicense,
            licenseURL: licenseURL ?? sourceURL,
            requiresAcceptance: true,
            sourceURL: sourceURL,
            commercialUseStatus: .reviewRequired
        )
    }
}

struct ForgeModelResourceEstimate: Codable, Hashable, Sendable {
    var unifiedMemoryBytes: UInt64
    var downloadBytes: Int64
    var isEstimate: Bool
}

enum ForgeParameterKind: String, Codable, Sendable {
    case integer
    case decimal
    case boolean
    case choice
    case text
    case seed
    case duration
    case resolution
    case aspectRatio
    case frameRate
    case image
    case video
    case audio
}

enum ForgeParameterValue: Codable, Hashable, Sendable {
    case integer(Int)
    case decimal(Double)
    case boolean(Bool)
    case text(String)
    case choice(String)

    var stringValue: String {
        switch self {
        case .integer(let v): return String(v)
        case .decimal(let v): return String(v)
        case .boolean(let v): return v ? "true" : "false"
        case .text(let v), .choice(let v): return v
        }
    }

    var doubleValue: Double? {
        switch self {
        case .decimal(let v): return v
        case .integer(let v): return Double(v)
        case .choice(let s), .text(let s): return Double(s)
        default: return nil
        }
    }
}

struct ForgeParameterSpec: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var label: String
    var kind: ForgeParameterKind
    var `default`: ForgeParameterValue?
    var minimum: Double?
    var maximum: Double?
    var step: Double?
    var choices: [String]
    var advanced: Bool
    var requiredCapability: ForgeModelCapability?

    init(
        id: String,
        label: String,
        kind: ForgeParameterKind,
        default defaultValue: ForgeParameterValue? = nil,
        minimum: Double? = nil,
        maximum: Double? = nil,
        step: Double? = nil,
        choices: [String] = [],
        advanced: Bool = false,
        requiredCapability: ForgeModelCapability? = nil
    ) {
        self.id = id
        self.label = label
        self.kind = kind
        self.default = defaultValue
        self.minimum = minimum
        self.maximum = maximum
        self.step = step
        self.choices = choices
        self.advanced = advanced
        self.requiredCapability = requiredCapability
    }
}

struct ForgeModelVariant: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var displayName: String
    var quantization: String?
    var estimate: ForgeModelResourceEstimate
    var huggingFaceRepoID: String? = nil
    var pipeline: String? = nil
    var turboAvailable: Bool = false
    var includesTextEncoder: Bool = false
    var recommendedMemoryGB: Int? = nil

    var resourceSummary: String {
        var parts: [String] = []
        if let quantization { parts.append(quantization) }
        if let pipeline { parts.append(pipeline) }
        if turboAvailable { parts.append("Turbo") }
        if includesTextEncoder { parts.append("encoder") }
        parts.append(ForgeByteFormat.bytes(estimate.downloadBytes))
        if let recommendedMemoryGB { parts.append("\(recommendedMemoryGB)+ GB") }
        return parts.joined(separator: " · ")
    }
}

struct ForgeModelDescriptor: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var displayName: String
    var family: ForgeModelFamily
    var modality: ForgeModality
    var capabilities: Set<ForgeModelCapability>
    var variants: [ForgeModelVariant]
    var parameters: [ForgeParameterSpec]
    var source: String
    var runtimeKind: ForgeModelRuntimeKind
    var huggingFaceRepoID: String?
    var license: ForgeModelLicense
    var privacy: ForgePrivacyKind
    var notes: String?
    var catalogSection: ForgeCatalogSection
    var mlxBackend: ForgeMLXBackend
    var ltxTextEncoderRepoID: String?

    init(
        id: String,
        displayName: String,
        family: ForgeModelFamily,
        modality: ForgeModality,
        capabilities: Set<ForgeModelCapability>,
        variants: [ForgeModelVariant],
        parameters: [ForgeParameterSpec],
        source: String,
        runtimeKind: ForgeModelRuntimeKind,
        huggingFaceRepoID: String? = nil,
        license: ForgeModelLicense,
        privacy: ForgePrivacyKind,
        notes: String? = nil,
        catalogSection: ForgeCatalogSection? = nil,
        mlxBackend: ForgeMLXBackend = .none,
        ltxTextEncoderRepoID: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.family = family
        self.modality = modality
        self.capabilities = capabilities
        self.variants = variants
        self.parameters = parameters
        self.source = source
        self.runtimeKind = runtimeKind
        self.huggingFaceRepoID = huggingFaceRepoID
        self.license = license
        self.privacy = privacy
        self.notes = notes
        self.catalogSection = catalogSection ?? Self.defaultSection(for: modality, family: family)
        self.mlxBackend = mlxBackend
        self.ltxTextEncoderRepoID = ltxTextEncoderRepoID
    }

    private static func defaultSection(for modality: ForgeModality, family: ForgeModelFamily) -> ForgeCatalogSection {
        if family == .museTalk { return .postProduction }
        switch modality {
        case .image: return .image
        case .video: return .video
        case .music: return .music
        case .voice, .soundEffect: return .voice
        case .language, .understanding: return .language
        }
    }

    func supports(_ capability: ForgeModelCapability) -> Bool {
        capabilities.contains(capability)
    }

    func parameter(id: String) -> ForgeParameterSpec? {
        parameters.first { $0.id == id }
    }

    /// Install is offered whenever a public weight repo exists. Ready is a
    /// separate state: files on disk *and* a verified runtime *and* hardware.
    var offersInstall: Bool {
        guard let repo = huggingFaceRepoID, !repo.isEmpty else { return false }
        return runtimeKind != .demo
    }

    /// In-process Swift MLX, managed mlx-serve, or Citadel LLM — not “hidden”.
    var hasCitadelRuntime: Bool {
        switch runtimeKind {
        case .citadelMLXLLM, .nativeMLXMedia, .nativeSwiftMLX, .managedExternalMLX, .demo:
            return true
        case .unavailable, .externalProcess:
            return false
        }
    }

    var isStudioGenerator: Bool {
        family != .museTalk && !capabilities.isSubset(of: [.lipSync])
    }

    var isInstalledOnDisk: Bool {
        if let repo = huggingFaceRepoID, CoworkMLXHubCache.isRepoComplete(repo) { return true }
        return variants.contains { variant in
            guard let repo = variant.huggingFaceRepoID, !repo.isEmpty else { return false }
            return CoworkMLXHubCache.isRepoComplete(repo)
        }
    }

    var installedHuggingFaceRepoID: String? {
        if let repo = huggingFaceRepoID, CoworkMLXHubCache.isRepoComplete(repo) { return repo }
        return variants.compactMap(\.huggingFaceRepoID).first { CoworkMLXHubCache.isRepoComplete($0) }
    }
}

struct ForgeProviderDescriptor: Hashable, Sendable, Identifiable {
    var id: String
    var displayName: String
    var privacy: ForgePrivacyKind
    var runtimeKind: ForgeModelRuntimeKind
}

enum ForgeCompatibilityClass: String, Sendable {
    case excellent
    case compatible
    case constrained
    case unsupported

    var label: String {
        switch self {
        case .excellent: return L10n.forgeCompatExcellent
        case .compatible: return L10n.forgeCompatCompatible
        case .constrained: return L10n.forgeCompatConstrained
        case .unsupported: return L10n.forgeUnsupported
        }
    }
}

enum ForgeModelCatalog {
    static func allStaticDescriptors() -> [ForgeModelDescriptor] {
        [sdxlTurbo, ltx25, ltx23, h3, fluxFamily, qwenImage, krea, minimaxMusic, aceStep, mmAudio, qwenTTS, museTalk, sam, seedVC]
    }

    static var sdxlTurbo: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.image.sdxl-turbo",
            displayName: "SDXL Turbo",
            family: .sdxl,
            modality: .image,
            capabilities: [.textToImage, .imageToImage],
            variants: [
                ForgeModelVariant(
                    id: "sdxl-turbo-default",
                    displayName: "SDXL Turbo",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 8 * 1_073_741_824,
                        downloadBytes: 6_500_000_000,
                        isEstimate: true
                    )
                )
            ],
            parameters: sdxlTurboParameters(),
            source: "Stability AI",
            runtimeKind: .nativeMLXMedia,
            huggingFaceRepoID: "stabilityai/sdxl-turbo",
            license: .review(
                sourceURL: "https://huggingface.co/stabilityai/sdxl-turbo",
                licenseURL: "https://huggingface.co/stabilityai/sdxl-turbo"
            ),
            privacy: .local,
            notes: L10n.forgeSDXLTurboNotes,
            mlxBackend: .citadelSwift
        )
    }

    static var ltx25: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.video.ltx-2.5",
            displayName: "LTX-2.5",
            family: .ltx,
            modality: .video,
            capabilities: [
                .textToVideo, .imageToVideo, .firstLastFrame, .audioDrivenVideo,
                .nativeSynchronizedAudio, .sequenceContinuation, .controlVideo
            ],
            variants: [
                ForgeModelVariant(
                    id: "ltx-2.5-mlx-serve-4bit",
                    displayName: "LTX-2.5 4-bit (mlx-serve)",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 48 * 1_073_741_824,
                        downloadBytes: 38_800_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "ddalcu/LTX-2.5-MLX-Serve-4bit",
                    pipeline: "distilled-AV",
                    turboAvailable: false,
                    includesTextEncoder: true,
                    recommendedMemoryGB: 48
                )
            ],
            parameters: videoParameters(
                includeFirstLast: true,
                includeNativeAudio: true,
                includeControl: true,
                timing: .mlxServe
            ),
            source: "Lightricks LTX-2.5 · mlx-serve",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: "ddalcu/LTX-2.5-MLX-Serve-4bit",
            license: .review(
                sourceURL: "https://huggingface.co/ddalcu/LTX-2.5-MLX-Serve-4bit",
                licenseURL: "https://huggingface.co/ddalcu/LTX-2.5-MLX-Serve-4bit"
            ),
            privacy: .local,
            notes: L10n.forgeLTX25Notes,
            mlxBackend: .mlxServe
        )
    }

    static var ltx23: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.video.ltx-2.3",
            displayName: "LTX-2.3 Distilled",
            family: .ltx,
            modality: .video,
            capabilities: [
                .textToVideo, .imageToVideo, .firstLastFrame, .audioDrivenVideo,
                .nativeSynchronizedAudio, .sequenceContinuation
            ],
            variants: [
                ForgeModelVariant(
                    id: "ltx-2.3-distilled-4bit",
                    displayName: "LTX-2.3 Distilled MLX 4-bit",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 24 * 1_073_741_824,
                        downloadBytes: 20_500_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: ForgeMLXPythonRuntime.ltxRepoID,
                    pipeline: "distilled-AV",
                    includesTextEncoder: false,
                    recommendedMemoryGB: 24
                )
            ],
            parameters: videoParameters(
                includeFirstLast: true,
                includeNativeAudio: true,
                includeControl: false,
                timing: .ltx23
            ),
            source: "Lightricks LTX-2.3 · PocketAI MLX",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: ForgeMLXPythonRuntime.ltxRepoID,
            license: .review(
                sourceURL: "https://huggingface.co/PocketAiHub/LTX-2.3-Distilled-MLX",
                licenseURL: "https://huggingface.co/PocketAiHub/LTX-2.3-Distilled-MLX"
            ),
            privacy: .local,
            notes: L10n.forgeLTX23Notes,
            mlxBackend: .managedPython,
            ltxTextEncoderRepoID: ForgeMLXPythonRuntime.ltxTextEncoderRepoID
        )
    }

    static var h3: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.video.h3",
            displayName: "H3",
            family: .h3,
            modality: .video,
            capabilities: [
                .textToVideo, .imageToVideo, .firstLastFrame, .referenceVideo,
                .nativeSynchronizedAudio, .audioDrivenVideo
            ],
            variants: [
                ForgeModelVariant(
                    id: "h3-fl2va-4bit",
                    displayName: "H3 FL2VA 4-bit",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 48 * 1_073_741_824,
                        downloadBytes: 40_300_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit",
                    pipeline: "FL2VA",
                    turboAvailable: true,
                    includesTextEncoder: true,
                    recommendedMemoryGB: 48
                ),
                ForgeModelVariant(
                    id: "h3-fl2va-8bit",
                    displayName: "H3 FL2VA 8-bit",
                    quantization: "8-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 64 * 1_073_741_824,
                        downloadBytes: 55_000_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "ddalcu/MiniMax-H3-FL2VA-MLX-Serve-8bit",
                    pipeline: "FL2VA",
                    turboAvailable: true,
                    includesTextEncoder: true,
                    recommendedMemoryGB: 64
                ),
                ForgeModelVariant(
                    id: "h3-ref2va-4bit",
                    displayName: "H3 Ref2VA 4-bit",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 48 * 1_073_741_824,
                        downloadBytes: 41_000_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "gabrielrocco/MiniMax-H3-Ref2VA-MLX-Serve-4bit",
                    pipeline: "Ref2VA",
                    turboAvailable: false,
                    includesTextEncoder: true,
                    recommendedMemoryGB: 48
                )
            ],
            parameters: videoParameters(
                includeFirstLast: true,
                includeNativeAudio: true,
                includeControl: false,
                timing: .mlxServe
            ),
            source: "MiniMax H3 · mlx-serve",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: "ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit",
            license: .review(
                sourceURL: "https://huggingface.co/ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit",
                licenseURL: "https://huggingface.co/ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit"
            ),
            privacy: .local,
            notes: L10n.forgeH3Notes,
            mlxBackend: .mlxServe
        )
    }

    static var fluxFamily: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.image.flux",
            displayName: "FLUX",
            family: .flux,
            modality: .image,
            capabilities: [.textToImage, .imageToImage, .identityReference],
            variants: [
                ForgeModelVariant(
                    id: "flux-default",
                    displayName: "FLUX",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 16 * 1_073_741_824, downloadBytes: 12_000_000_000, isEstimate: true)
                )
            ],
            parameters: imageParameters(),
            source: "Black Forest Labs",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "black-forest-labs/FLUX.1-schnell",
            license: .review(
                sourceURL: "https://huggingface.co/black-forest-labs/FLUX.1-schnell",
                licenseURL: "https://huggingface.co/black-forest-labs/FLUX.1-schnell"
            ),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var qwenImage: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.image.qwen",
            displayName: "Qwen Image",
            family: .qwenImage,
            modality: .image,
            capabilities: [.textToImage, .imageEdit, .inpaint, .outpaint, .repaint],
            variants: [
                ForgeModelVariant(
                    id: "qwen-image-default",
                    displayName: "Qwen Image",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 12 * 1_073_741_824, downloadBytes: 8_000_000_000, isEstimate: true)
                )
            ],
            parameters: imageParameters(includeMask: true),
            source: "Qwen",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "Qwen/Qwen-Image",
            license: .review(sourceURL: "https://huggingface.co/Qwen/Qwen-Image"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var krea: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.image.krea",
            displayName: "Krea",
            family: .krea,
            modality: .image,
            capabilities: [.textToImage, .imageToImage],
            variants: [
                ForgeModelVariant(
                    id: "krea-default",
                    displayName: "Krea",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 12 * 1_073_741_824, downloadBytes: 6_000_000_000, isEstimate: true)
                )
            ],
            parameters: imageParameters(),
            source: "Krea",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "black-forest-labs/FLUX.1-Krea-dev",
            license: .review(sourceURL: "https://huggingface.co/black-forest-labs/FLUX.1-Krea-dev"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var minimaxMusic: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.audio.minimax-music",
            displayName: "MiniMax Music 3",
            family: .minimaxMusic,
            modality: .music,
            capabilities: [.textToMusic, .lyricsToMusic],
            variants: [
                ForgeModelVariant(
                    id: "minimax-music3-8bit",
                    displayName: "MiniMax Music 3 8-bit",
                    quantization: "8-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 24 * 1_073_741_824,
                        downloadBytes: 13_500_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "ddalcu/MiniMax-Music3-MLX-Serve-8bit",
                    pipeline: "Music3",
                    includesTextEncoder: true,
                    recommendedMemoryGB: 24
                )
            ],
            parameters: musicParameters(),
            source: "MiniMax Music 3 · mlx-serve",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: "ddalcu/MiniMax-Music3-MLX-Serve-8bit",
            license: .review(
                sourceURL: "https://huggingface.co/ddalcu/MiniMax-Music3-MLX-Serve-8bit",
                licenseURL: "https://huggingface.co/ddalcu/MiniMax-Music3-MLX-Serve-8bit"
            ),
            privacy: .local,
            notes: L10n.forgeMusic3Notes,
            mlxBackend: .mlxServe
        )
    }

    static var aceStep: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.audio.ace-step",
            displayName: "ACE-Step 1.5",
            family: .aceStep,
            modality: .music,
            capabilities: [.textToMusic, .lyricsToMusic, .audioContinuation],
            variants: [
                ForgeModelVariant(
                    id: "ace-step-1.5-xl-turbo-4bit",
                    displayName: "ACE-Step 1.5 XL Turbo 4-bit",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 16 * 1_073_741_824,
                        downloadBytes: 4_300_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "ddalcu/ACE-Step-1.5-XL-Turbo-MLX-Serve-4bit",
                    pipeline: "ACE-Step 1.5 Turbo",
                    turboAvailable: true,
                    includesTextEncoder: true,
                    recommendedMemoryGB: 16
                ),
                ForgeModelVariant(
                    id: "ace-step-1.5-mlx-4bit",
                    displayName: "ACE-Step 1.5 MLX 4-bit",
                    quantization: "4-bit",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 16 * 1_073_741_824,
                        downloadBytes: 5_270_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "mlx-community/ACE-Step1.5-MLX-4bit",
                    pipeline: "ACE-Step 1.5",
                    includesTextEncoder: true,
                    recommendedMemoryGB: 16
                )
            ],
            parameters: musicParameters(),
            source: "ACE-Step 1.5 · mlx-serve",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: "ddalcu/ACE-Step-1.5-XL-Turbo-MLX-Serve-4bit",
            license: .review(
                sourceURL: "https://huggingface.co/ddalcu/ACE-Step-1.5-XL-Turbo-MLX-Serve-4bit",
                licenseURL: "https://huggingface.co/ddalcu/ACE-Step-1.5-XL-Turbo-MLX-Serve-4bit"
            ),
            privacy: .local,
            notes: L10n.forgeACEStepNotes,
            mlxBackend: .mlxServe
        )
    }

    static var mmAudio: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.audio.mmaudio",
            displayName: "MMAudio",
            family: .mmAudio,
            modality: .soundEffect,
            capabilities: [.soundEffect],
            variants: [
                ForgeModelVariant(
                    id: "mmaudio-default",
                    displayName: "MMAudio",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 8 * 1_073_741_824, downloadBytes: 3_000_000_000, isEstimate: true)
                )
            ],
            parameters: [
                ForgeParameterSpec(id: "duration", label: L10n.forgeParamDuration, kind: .duration, default: .decimal(5), minimum: 0.5, maximum: 30),
                ForgeParameterSpec(id: "intensity", label: L10n.forgeParamIntensity, kind: .decimal, default: .decimal(0.7), minimum: 0, maximum: 1, step: 0.05),
                ForgeParameterSpec(id: "seed", label: L10n.forgeParamSeed, kind: .seed, default: .integer(0), advanced: true)
            ],
            source: "MMAudio",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "hkchengrex/MMAudio",
            license: .review(sourceURL: "https://huggingface.co/hkchengrex/MMAudio"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var qwenTTS: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.audio.qwen-tts",
            displayName: "Qwen TTS",
            family: .qwenTTS,
            modality: .voice,
            capabilities: [.textToSpeech, .voiceReference],
            variants: [
                ForgeModelVariant(
                    id: "qwen-tts-default",
                    displayName: "Qwen TTS",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 6 * 1_073_741_824, downloadBytes: 2_000_000_000, isEstimate: true)
                )
            ],
            parameters: [
                ForgeParameterSpec(id: "language", label: L10n.forgeParamLanguage, kind: .choice, default: .choice("en"), choices: ["en", "fr", "zh"]),
                ForgeParameterSpec(id: "speed", label: L10n.forgeParamSpeed, kind: .decimal, default: .decimal(1.0), minimum: 0.5, maximum: 2.0, step: 0.05, advanced: true)
            ],
            source: "Qwen",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "Qwen/Qwen2.5-Omni-7B",
            license: .review(sourceURL: "https://huggingface.co/Qwen/Qwen2.5-Omni-7B"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var museTalk: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.edit.musetalk",
            displayName: "MuseTalk",
            family: .museTalk,
            modality: .video,
            capabilities: [.lipSync],
            variants: [
                ForgeModelVariant(
                    id: "musetalk-1.5-q8",
                    displayName: "MuseTalk 1.5 q8",
                    quantization: "q8",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 8 * 1_073_741_824,
                        downloadBytes: 1_640_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "mlx-community/MuseTalk-1.5-q8",
                    pipeline: "lip-sync",
                    recommendedMemoryGB: 16
                ),
                ForgeModelVariant(
                    id: "musetalk-1.5-q4",
                    displayName: "MuseTalk 1.5 q4",
                    quantization: "q4",
                    estimate: ForgeModelResourceEstimate(
                        unifiedMemoryBytes: 6 * 1_073_741_824,
                        downloadBytes: 1_200_000_000,
                        isEstimate: true
                    ),
                    huggingFaceRepoID: "mlx-community/MuseTalk-1.5-q4",
                    pipeline: "lip-sync",
                    recommendedMemoryGB: 12
                )
            ],
            parameters: [],
            source: "MuseTalk · mlx-community",
            runtimeKind: .managedExternalMLX,
            huggingFaceRepoID: "mlx-community/MuseTalk-1.5-q8",
            license: .review(
                sourceURL: "https://huggingface.co/mlx-community/MuseTalk-1.5-q8",
                licenseURL: "https://huggingface.co/mlx-community/MuseTalk-1.5-q8"
            ),
            privacy: .local,
            notes: L10n.forgeMuseTalkNotes,
            catalogSection: .postProduction,
            mlxBackend: .managedPython
        )
    }

    static var sam: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.edit.sam",
            displayName: "SAM",
            family: .sam,
            modality: .understanding,
            capabilities: [.segmentation],
            variants: [
                ForgeModelVariant(
                    id: "sam-default",
                    displayName: "SAM",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 4 * 1_073_741_824, downloadBytes: 2_500_000_000, isEstimate: true)
                )
            ],
            parameters: [],
            source: "Segment Anything",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "facebook/sam2.1-hiera-large",
            license: .review(sourceURL: "https://huggingface.co/facebook/sam2.1-hiera-large"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static var seedVC: ForgeModelDescriptor {
        ForgeModelDescriptor(
            id: "forge.audio.seed-vc",
            displayName: "Seed-VC",
            family: .seedVC,
            modality: .voice,
            capabilities: [.voiceConversion],
            variants: [
                ForgeModelVariant(
                    id: "seed-vc-default",
                    displayName: "Seed-VC",
                    estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 6 * 1_073_741_824, downloadBytes: 2_000_000_000, isEstimate: true)
                )
            ],
            parameters: [],
            source: "Seed-VC",
            runtimeKind: .unavailable,
            huggingFaceRepoID: "Plachtaa/seed-vc",
            license: .review(sourceURL: "https://huggingface.co/Plachtaa/seed-vc"),
            privacy: .local,
            notes: L10n.forgeRuntimePendingAdapter
        )
    }

    static func llmDescriptors() -> [ForgeModelDescriptor] {
        CoworkMLXModelCatalog.models.map { info in
            ForgeModelDescriptor(
                id: "forge.llm.\(info.id)",
                displayName: info.displayName,
                family: .citadelLLM,
                modality: .language,
                capabilities: [.languagePlanning, .promptEnhancement, .visionUnderstanding],
                variants: [
                    ForgeModelVariant(
                        id: info.id,
                        displayName: info.displayName,
                        quantization: "4bit",
                        estimate: ForgeModelResourceEstimate(
                            unifiedMemoryBytes: UInt64(info.minRAMGB) * 1_073_741_824,
                            downloadBytes: info.expectedDownloadBytes,
                            isEstimate: true
                        )
                    )
                ],
                parameters: [],
                source: info.id,
                runtimeKind: .citadelMLXLLM,
                huggingFaceRepoID: info.id,
                license: ForgeModelLicense(
                    licenseName: L10n.forgeReviewModelLicense,
                    licenseURL: "https://huggingface.co/\(info.id)",
                    requiresAcceptance: false,
                    sourceURL: "https://huggingface.co/\(info.id)",
                    commercialUseStatus: .reviewRequired
                ),
                privacy: .local,
                notes: info.detailSubtitle
            )
        }
    }

    static func demoDescriptors() -> [ForgeModelDescriptor] {
        [
            ForgeModelDescriptor(
                id: "forge.demo.image",
                displayName: "Forge Demo Image",
                family: .demo,
                modality: .image,
                capabilities: [.textToImage, .imageToImage, .imageEdit, .inpaint, .outpaint, .repaint],
                variants: [
                    ForgeModelVariant(
                        id: "demo-image",
                        displayName: "Demo Image",
                        estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 256 * 1_048_576, downloadBytes: 0, isEstimate: false)
                    )
                ],
                parameters: imageParameters(),
                source: "Citadel",
                runtimeKind: .demo,
                license: ForgeModelLicense(licenseName: "Citadel", requiresAcceptance: false, commercialUseStatus: .permitted),
                privacy: .local,
                notes: nil
            ),
            ForgeModelDescriptor(
                id: "forge.demo.video",
                displayName: "Forge Demo Video",
                family: .demo,
                modality: .video,
                capabilities: [.textToVideo, .imageToVideo, .firstLastFrame, .nativeSynchronizedAudio, .audioDrivenVideo],
                variants: [
                    ForgeModelVariant(
                        id: "demo-video",
                        displayName: "Demo Video",
                        estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 512 * 1_048_576, downloadBytes: 0, isEstimate: false)
                    )
                ],
                parameters: videoParameters(includeFirstLast: true, includeNativeAudio: true, includeControl: false),
                source: "Citadel",
                runtimeKind: .demo,
                license: ForgeModelLicense(licenseName: "Citadel", requiresAcceptance: false, commercialUseStatus: .permitted),
                privacy: .local,
                notes: nil
            ),
            ForgeModelDescriptor(
                id: "forge.demo.audio",
                displayName: "Forge Demo Audio",
                family: .demo,
                modality: .music,
                capabilities: [.textToMusic, .lyricsToMusic, .textToSpeech, .soundEffect],
                variants: [
                    ForgeModelVariant(
                        id: "demo-audio",
                        displayName: "Demo Audio",
                        estimate: ForgeModelResourceEstimate(unifiedMemoryBytes: 128 * 1_048_576, downloadBytes: 0, isEstimate: false)
                    )
                ],
                parameters: musicParameters(),
                source: "Citadel",
                runtimeKind: .demo,
                license: ForgeModelLicense(licenseName: "Citadel", requiresAcceptance: false, commercialUseStatus: .permitted),
                privacy: .local,
                notes: nil
            )
        ]
    }

    enum VideoTimingProfile {
        case mlxServe
        case ltx23
        case generic

        var durationChoices: [String] {
            switch self {
            case .mlxServe: return ForgeVideoTiming.durationChoices(maxFrames: ForgeVideoTiming.mlxServeMaxFrames)
            case .ltx23: return ForgeVideoTiming.durationChoices(maxFrames: ForgeVideoTiming.ltx23MaxFrames)
            case .generic: return []
            }
        }

        var defaultDuration: String {
            durationChoices.last ?? "4"
        }

        var fpsChoices: [String] {
            switch self {
            case .mlxServe, .ltx23: return ForgeVideoTiming.mlxServeFPS
            case .generic: return ["24", "25", "30"]
            }
        }
    }

    static func videoParameters(
        includeFirstLast: Bool,
        includeNativeAudio: Bool,
        includeControl: Bool,
        timing: VideoTimingProfile = .generic
    ) -> [ForgeParameterSpec] {
        let durationSpec: ForgeParameterSpec
        if timing.durationChoices.isEmpty {
            durationSpec = ForgeParameterSpec(
                id: "duration",
                label: L10n.forgeParamDuration,
                kind: .duration,
                default: .decimal(4),
                minimum: 1,
                maximum: 16,
                step: 1
            )
        } else {
            durationSpec = ForgeParameterSpec(
                id: "duration",
                label: L10n.forgeParamDuration,
                kind: .duration,
                default: .choice(timing.defaultDuration),
                minimum: Double(timing.durationChoices.first ?? "1"),
                maximum: Double(timing.defaultDuration),
                step: 1,
                choices: timing.durationChoices
            )
        }
        var specs: [ForgeParameterSpec] = [
            durationSpec,
            ForgeParameterSpec(
                id: "fps",
                label: L10n.forgeParamFrameRate,
                kind: .frameRate,
                default: .choice("24"),
                choices: timing.fpsChoices
            ),
            ForgeParameterSpec(id: "seed", label: L10n.forgeParamSeed, kind: .seed, default: .integer(0), advanced: true)
        ]
        if includeFirstLast {
            specs.append(ForgeParameterSpec(id: "startFrame", label: L10n.forgeStartFrame, kind: .image, requiredCapability: .firstLastFrame))
            specs.append(ForgeParameterSpec(id: "endFrame", label: L10n.forgeEndFrame, kind: .image, requiredCapability: .firstLastFrame))
        }
        if includeNativeAudio {
            specs.append(ForgeParameterSpec(id: "nativeAudio", label: L10n.forgeGenerateSynchronizedAudio, kind: .boolean, default: .boolean(false), requiredCapability: .nativeSynchronizedAudio))
        }
        if includeControl {
            specs.append(ForgeParameterSpec(id: "controlVideo", label: L10n.forgeControlVideo, kind: .video, requiredCapability: .controlVideo))
        }
        return specs
    }

    static func sdxlTurboParameters() -> [ForgeParameterSpec] {
        [
            ForgeParameterSpec(id: "steps", label: L10n.forgeParamSteps, kind: .integer, default: .integer(2), minimum: 1, maximum: 8, advanced: true),
            ForgeParameterSpec(id: "guidance", label: L10n.forgeParamGuidance, kind: .decimal, default: .decimal(0), minimum: 0, maximum: 4, step: 0.1, advanced: true),
            ForgeParameterSpec(id: "seed", label: L10n.forgeParamSeed, kind: .seed, default: .integer(0))
        ]
    }

    static func imageParameters(includeMask: Bool = false) -> [ForgeParameterSpec] {
        var specs: [ForgeParameterSpec] = [
            ForgeParameterSpec(id: "steps", label: L10n.forgeParamSteps, kind: .integer, default: .integer(20), minimum: 4, maximum: 50, advanced: true),
            ForgeParameterSpec(id: "guidance", label: L10n.forgeParamGuidance, kind: .decimal, default: .decimal(3.5), minimum: 1, maximum: 12, step: 0.1, advanced: true),
            ForgeParameterSpec(id: "seed", label: L10n.forgeParamSeed, kind: .seed, default: .integer(0))
        ]
        if includeMask {
            specs.append(ForgeParameterSpec(id: "mask", label: L10n.forgeMask, kind: .image, requiredCapability: .inpaint))
        }
        return specs
    }

    static func musicParameters() -> [ForgeParameterSpec] {
        [
            ForgeParameterSpec(id: "duration", label: L10n.forgeParamDuration, kind: .duration, default: .decimal(30), minimum: 5, maximum: 180, step: 1),
            ForgeParameterSpec(id: "instrumental", label: L10n.forgeParamInstrumental, kind: .boolean, default: .boolean(false)),
            ForgeParameterSpec(id: "lyrics", label: L10n.forgeParamLyrics, kind: .text),
            ForgeParameterSpec(id: "seed", label: L10n.forgeParamSeed, kind: .seed, default: .integer(0), advanced: true)
        ]
    }
}

struct ForgeModelRegistry: Sendable {
    var descriptors: [ForgeModelDescriptor]

    init(includeDemo: Bool) {
        var items = ForgeModelCatalog.allStaticDescriptors() + ForgeModelCatalog.llmDescriptors()
        if includeDemo {
            items.append(contentsOf: ForgeModelCatalog.demoDescriptors())
        }
        self.descriptors = items
    }

    func descriptor(id: String) -> ForgeModelDescriptor? {
        descriptors.first { $0.id == id }
    }

    func descriptors(for modality: ForgeModality) -> [ForgeModelDescriptor] {
        descriptors.filter { $0.modality == modality }
    }

    func descriptors(supporting capability: ForgeModelCapability) -> [ForgeModelDescriptor] {
        descriptors.filter { $0.supports(capability) }
    }

    func matching(query: String) -> [ForgeModelDescriptor] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return descriptors }
        return descriptors.filter {
            $0.displayName.lowercased().contains(q)
                || $0.id.lowercased().contains(q)
                || $0.family.rawValue.lowercased().contains(q)
                || $0.modality.label.lowercased().contains(q)
        }
    }
}

enum ForgeRuntimeFlags {
    static var allowDemoProviders: Bool {
        if ProcessInfo.processInfo.environment["CITADEL_FORGE_DEMO"] == "1" { return true }
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return true }
        return false
    }
}
