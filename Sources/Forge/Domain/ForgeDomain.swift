import Foundation

enum ForgeProjectType: String, Codable, CaseIterable, Sendable, Identifiable {
    case freeform
    case musicVideo
    case shortFilm
    case imageCollection
    case audioProject

    var id: String { rawValue }

    var label: String {
        switch self {
        case .freeform: return L10n.forgeProjectFreeform
        case .musicVideo: return L10n.forgeProjectMusicVideo
        case .shortFilm: return L10n.forgeProjectShortFilm
        case .imageCollection: return L10n.forgeProjectImageCollection
        case .audioProject: return L10n.forgeProjectAudio
        }
    }

    var defaultAudioDisposition: ForgeAudioDisposition {
        switch self {
        case .musicVideo: return .sourceMaster
        case .shortFilm: return .generated
        default: return .sourceMaster
        }
    }
}

enum ForgeAspectRatio: String, Codable, CaseIterable, Sendable {
    case square
    case widescreen
    case cinematic
    case portrait
    case vertical

    var size: (width: Int, height: Int) {
        switch self {
        case .square: return (1080, 1080)
        case .widescreen: return (1920, 1080)
        case .cinematic: return (1920, 816)
        case .portrait: return (1080, 1350)
        case .vertical: return (1080, 1920)
        }
    }

    var label: String {
        switch self {
        case .square: return "1:1"
        case .widescreen: return "16:9"
        case .cinematic: return "21:9"
        case .portrait: return "4:5"
        case .vertical: return "9:16"
        }
    }
}

struct ForgeResolution: Codable, Hashable, Sendable {
    var width: Int
    var height: Int

    static let hd = ForgeResolution(width: 1920, height: 1080)
    static let square = ForgeResolution(width: 1080, height: 1080)

    var label: String { "\(width)×\(height)" }
}

enum ForgeAssetKind: String, Codable, CaseIterable, Sendable {
    case image
    case video
    case audio
    case generatedImage
    case generatedVideo
    case music
    case voice
    case soundEffect
    case mask
    case reference
    case thumbnail
    case intermediateRender

    var isVideo: Bool { self == .video || self == .generatedVideo || self == .intermediateRender }
    var isAudio: Bool { self == .audio || self == .music || self == .voice || self == .soundEffect }
    var isImage: Bool { self == .image || self == .generatedImage || self == .mask || self == .thumbnail || self == .reference }
}

enum ForgeReferenceRole: String, Codable, CaseIterable, Sendable {
    case character
    case face
    case location
    case style
    case motion
    case voice
    case soundtrack
    case firstFrame
    case lastFrame
    case controlVideo
    case mask
    case genericImage
}

enum ForgeAudioDisposition: String, Codable, CaseIterable, Sendable {
    case sourceMaster
    case generated
    case mixed
    case muted

    var label: String {
        switch self {
        case .sourceMaster: return L10n.forgeKeepSourceAudio
        case .generated: return L10n.forgeGenerateSynchronizedAudio
        case .mixed: return L10n.forgeAudioMixed
        case .muted: return L10n.forgeAudioMuted
        }
    }
}

enum ForgePrivacyKind: String, Codable, Sendable {
    case local
    case externalLocalRuntime
    case remoteCloud
}

struct ForgeProvenance: Codable, Hashable, Sendable {
    var createdAt: Date
    var modelID: String?
    var modelVariant: String?
    var seed: Int?
    var prompt: String?
    var parameters: [String: ForgeParameterValue]
    var referenceAssetIDs: [UUID]
    var parentAssetID: UUID?
    var providerID: String?
    var runtimeKind: String?
    var jobID: UUID?

    init(
        createdAt: Date = Date(),
        modelID: String? = nil,
        modelVariant: String? = nil,
        seed: Int? = nil,
        prompt: String? = nil,
        parameters: [String: ForgeParameterValue] = [:],
        referenceAssetIDs: [UUID] = [],
        parentAssetID: UUID? = nil,
        providerID: String? = nil,
        runtimeKind: String? = nil,
        jobID: UUID? = nil
    ) {
        self.createdAt = createdAt
        self.modelID = modelID
        self.modelVariant = modelVariant
        self.seed = seed
        self.prompt = prompt
        self.parameters = parameters
        self.referenceAssetIDs = referenceAssetIDs
        self.parentAssetID = parentAssetID
        self.providerID = providerID
        self.runtimeKind = runtimeKind
        self.jobID = jobID
    }
}

struct ForgeAsset: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var kind: ForgeAssetKind
    var displayName: String
    var relativePath: String?
    var bookmarkData: Data?
    var contentHash: String?
    var duration: ForgeRationalTime?
    var pixelWidth: Int?
    var pixelHeight: Int?
    var frameRate: Double?
    var sampleRate: Double?
    var channels: Int?
    var provenance: ForgeProvenance
    var favorite: Bool
    var metadata: [String: String]

    init(
        id: UUID = UUID(),
        kind: ForgeAssetKind,
        displayName: String,
        relativePath: String? = nil,
        bookmarkData: Data? = nil,
        contentHash: String? = nil,
        duration: ForgeRationalTime? = nil,
        pixelWidth: Int? = nil,
        pixelHeight: Int? = nil,
        frameRate: Double? = nil,
        sampleRate: Double? = nil,
        channels: Int? = nil,
        provenance: ForgeProvenance = ForgeProvenance(),
        favorite: Bool = false,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.relativePath = relativePath
        self.bookmarkData = bookmarkData
        self.contentHash = contentHash
        self.duration = duration
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.frameRate = frameRate
        self.sampleRate = sampleRate
        self.channels = channels
        self.provenance = provenance
        self.favorite = favorite
        self.metadata = metadata
    }
}

struct ForgeReferenceMedia: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var assetID: UUID
    var role: ForgeReferenceRole
    var notes: String?

    init(id: UUID = UUID(), assetID: UUID, role: ForgeReferenceRole, notes: String? = nil) {
        self.id = id
        self.assetID = assetID
        self.role = role
        self.notes = notes
    }
}

enum ForgeShotStatus: String, Codable, Sendable {
    case planned
    case ready
    case queued
    case rendering
    case succeeded
    case failed
    case locked
}

struct ForgeContinuityState: Codable, Hashable, Sendable {
    var activeCharacterIDs: [UUID]
    var appearanceReferenceIDs: [UUID]
    var costume: String?
    var location: String?
    var timeOfDay: String?
    var dominantLighting: String?
    var cameraSide: String?
    var previousEndingAssetID: UUID?
    var movementDirection: String?
    var importantProps: [String]

    init(
        activeCharacterIDs: [UUID] = [],
        appearanceReferenceIDs: [UUID] = [],
        costume: String? = nil,
        location: String? = nil,
        timeOfDay: String? = nil,
        dominantLighting: String? = nil,
        cameraSide: String? = nil,
        previousEndingAssetID: UUID? = nil,
        movementDirection: String? = nil,
        importantProps: [String] = []
    ) {
        self.activeCharacterIDs = activeCharacterIDs
        self.appearanceReferenceIDs = appearanceReferenceIDs
        self.costume = costume
        self.location = location
        self.timeOfDay = timeOfDay
        self.dominantLighting = dominantLighting
        self.cameraSide = cameraSide
        self.previousEndingAssetID = previousEndingAssetID
        self.movementDirection = movementDirection
        self.importantProps = importantProps
    }
}

struct ForgeShot: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var order: Int
    var sceneID: UUID?
    var timelineRange: ForgeTimeRange
    var sourceAudioRange: ForgeTimeRange?
    var prompt: String
    var negativePrompt: String?
    var visualDescription: String
    var cameraInstruction: String?
    var references: [ForgeReferenceMedia]
    var startFrameAssetID: UUID?
    var endFrameAssetID: UUID?
    var speakerName: String?
    var modelID: String?
    var parameters: [String: ForgeParameterValue]
    var seed: Int?
    var status: ForgeShotStatus
    var outputAssetID: UUID?
    var versionIDs: [UUID]
    var activeVersionID: UUID?
    var locked: Bool
    var continuity: ForgeContinuityState
    var notes: String?

    init(
        id: UUID = UUID(),
        order: Int,
        sceneID: UUID? = nil,
        timelineRange: ForgeTimeRange,
        sourceAudioRange: ForgeTimeRange? = nil,
        prompt: String = "",
        negativePrompt: String? = nil,
        visualDescription: String = "",
        cameraInstruction: String? = nil,
        references: [ForgeReferenceMedia] = [],
        startFrameAssetID: UUID? = nil,
        endFrameAssetID: UUID? = nil,
        speakerName: String? = nil,
        modelID: String? = nil,
        parameters: [String: ForgeParameterValue] = [:],
        seed: Int? = nil,
        status: ForgeShotStatus = .planned,
        outputAssetID: UUID? = nil,
        versionIDs: [UUID] = [],
        activeVersionID: UUID? = nil,
        locked: Bool = false,
        continuity: ForgeContinuityState = ForgeContinuityState(),
        notes: String? = nil
    ) {
        self.id = id
        self.order = order
        self.sceneID = sceneID
        self.timelineRange = timelineRange
        self.sourceAudioRange = sourceAudioRange
        self.prompt = prompt
        self.negativePrompt = negativePrompt
        self.visualDescription = visualDescription
        self.cameraInstruction = cameraInstruction
        self.references = references
        self.startFrameAssetID = startFrameAssetID
        self.endFrameAssetID = endFrameAssetID
        self.speakerName = speakerName
        self.modelID = modelID
        self.parameters = parameters
        self.seed = seed
        self.status = status
        self.outputAssetID = outputAssetID
        self.versionIDs = versionIDs
        self.activeVersionID = activeVersionID
        self.locked = locked
        self.continuity = continuity
        self.notes = notes
    }
}

struct ForgeTimelineClip: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var assetID: UUID
    var range: ForgeTimeRange
    var sourceRange: ForgeTimeRange?
    var lane: ForgeTimelineLaneKind
    var shotID: UUID?

    init(
        id: UUID = UUID(),
        assetID: UUID,
        range: ForgeTimeRange,
        sourceRange: ForgeTimeRange? = nil,
        lane: ForgeTimelineLaneKind,
        shotID: UUID? = nil
    ) {
        self.id = id
        self.assetID = assetID
        self.range = range
        self.sourceRange = sourceRange
        self.lane = lane
        self.shotID = shotID
    }
}

enum ForgeTimelineLaneKind: String, Codable, Sendable {
    case video
    case audio
    case overlay
}

struct ForgeTimeline: Codable, Hashable, Sendable {
    var clips: [ForgeTimelineClip]
    var soundtrackAssetID: UUID?
    var playhead: ForgeRationalTime

    init(
        clips: [ForgeTimelineClip] = [],
        soundtrackAssetID: UUID? = nil,
        playhead: ForgeRationalTime = .zero
    ) {
        self.clips = clips
        self.soundtrackAssetID = soundtrackAssetID
        self.playhead = playhead
    }

    var videoClips: [ForgeTimelineClip] { clips.filter { $0.lane == .video } }
    var audioClips: [ForgeTimelineClip] { clips.filter { $0.lane == .audio } }
}

struct ForgeGenerationHistoryEntry: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var createdAt: Date
    var modality: ForgeModality
    var modelID: String?
    var prompt: String
    var parameters: [String: ForgeParameterValue]
    var seed: Int?
    var resultAssetID: UUID?
    var jobID: UUID?
    var errorDescription: String?

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        modality: ForgeModality,
        modelID: String? = nil,
        prompt: String,
        parameters: [String: ForgeParameterValue] = [:],
        seed: Int? = nil,
        resultAssetID: UUID? = nil,
        jobID: UUID? = nil,
        errorDescription: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.modality = modality
        self.modelID = modelID
        self.prompt = prompt
        self.parameters = parameters
        self.seed = seed
        self.resultAssetID = resultAssetID
        self.jobID = jobID
        self.errorDescription = errorDescription
    }
}

enum ForgeAuteurReviewMode: String, Codable, Sendable {
    case review
    case automatic
}

enum ForgeAuteurStage: String, Codable, CaseIterable, Sendable {
    case intent
    case sourceAnalysis
    case treatment
    case sceneMap
    case shotPlan
    case referencePreparation
    case promptCompilation
    case storyboardReview
    case renderQueue
    case continuityPass
    case assembly
    case finishing

    var label: String {
        switch self {
        case .intent: return L10n.forgeAuteurIntent
        case .sourceAnalysis: return L10n.forgeAuteurSourceAnalysis
        case .treatment: return L10n.forgeAuteurTreatment
        case .sceneMap: return L10n.forgeAuteurSceneMap
        case .shotPlan: return L10n.forgeAuteurShotPlan
        case .referencePreparation: return L10n.forgeAuteurReferences
        case .promptCompilation: return L10n.forgeAuteurPrompts
        case .storyboardReview: return L10n.forgeAuteurStoryboard
        case .renderQueue: return L10n.forgeAuteurRenderQueue
        case .continuityPass: return L10n.forgeAuteurContinuity
        case .assembly: return L10n.forgeAuteurAssembly
        case .finishing: return L10n.forgeAuteurFinishing
        }
    }
}

struct ForgeScene: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var purpose: String
    var duration: ForgeTimeRange
    var location: String?
    var characterNames: [String]
    var visualProgression: String
    var audioRange: ForgeTimeRange?
    var continuityNotes: String?

    init(
        id: UUID = UUID(),
        purpose: String,
        duration: ForgeTimeRange,
        location: String? = nil,
        characterNames: [String] = [],
        visualProgression: String = "",
        audioRange: ForgeTimeRange? = nil,
        continuityNotes: String? = nil
    ) {
        self.id = id
        self.purpose = purpose
        self.duration = duration
        self.location = location
        self.characterNames = characterNames
        self.visualProgression = visualProgression
        self.audioRange = audioRange
        self.continuityNotes = continuityNotes
    }
}

struct ForgeAuteurConfiguration: Codable, Hashable, Sendable {
    var reviewMode: ForgeAuteurReviewMode
    var idea: String
    var tone: String
    var visualStyle: String
    var targetDuration: ForgeRationalTime
    var preferredModelIDs: [String]
    var characterNames: [String]
    var locationNames: [String]
    var treatment: String
    var scenes: [ForgeScene]
    var shots: [ForgeShot]
    var stage: ForgeAuteurStage
    var lastRunID: UUID?

    init(
        reviewMode: ForgeAuteurReviewMode = .review,
        idea: String = "",
        tone: String = "",
        visualStyle: String = "",
        targetDuration: ForgeRationalTime = ForgeRationalTime(seconds: 30),
        preferredModelIDs: [String] = [],
        characterNames: [String] = [],
        locationNames: [String] = [],
        treatment: String = "",
        scenes: [ForgeScene] = [],
        shots: [ForgeShot] = [],
        stage: ForgeAuteurStage = .intent,
        lastRunID: UUID? = nil
    ) {
        self.reviewMode = reviewMode
        self.idea = idea
        self.tone = tone
        self.visualStyle = visualStyle
        self.targetDuration = targetDuration
        self.preferredModelIDs = preferredModelIDs
        self.characterNames = characterNames
        self.locationNames = locationNames
        self.treatment = treatment
        self.scenes = scenes
        self.shots = shots
        self.stage = stage
        self.lastRunID = lastRunID
    }
}

struct ForgeAuteurRun: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var projectType: ForgeProjectType
    var stage: ForgeAuteurStage
    var renderedShotCount: Int
    var totalShotCount: Int
    var thumbnailAssetID: UUID?

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        projectType: ForgeProjectType,
        stage: ForgeAuteurStage,
        renderedShotCount: Int = 0,
        totalShotCount: Int = 0,
        thumbnailAssetID: UUID? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.projectType = projectType
        self.stage = stage
        self.renderedShotCount = renderedShotCount
        self.totalShotCount = totalShotCount
        self.thumbnailAssetID = thumbnailAssetID
    }
}

struct ForgeRenderConfiguration: Codable, Hashable, Sendable {
    var codec: ForgeExportCodec
    var includeGrain: Bool
    var normalizeColor: Bool
    var audioDisposition: ForgeAudioDisposition
    var filenameStem: String

    init(
        codec: ForgeExportCodec = .h264,
        includeGrain: Bool = false,
        normalizeColor: Bool = false,
        audioDisposition: ForgeAudioDisposition = .sourceMaster,
        filenameStem: String = "forge-export"
    ) {
        self.codec = codec
        self.includeGrain = includeGrain
        self.normalizeColor = normalizeColor
        self.audioDisposition = audioDisposition
        self.filenameStem = filenameStem
    }
}

enum ForgeExportCodec: String, Codable, CaseIterable, Sendable {
    case h264
    case hevc

    var label: String {
        switch self {
        case .h264: return "H.264"
        case .hevc: return "HEVC"
        }
    }

    var uti: String {
        switch self {
        case .h264: return "public.mpeg-4"
        case .hevc: return "public.hevc"
        }
    }
}

struct ForgeModelSelection: Codable, Hashable, Sendable {
    var imageModelID: String?
    var videoModelID: String?
    var musicModelID: String?
    var voiceModelID: String?
    var plannerModelID: String?
}

struct ForgeProject: Codable, Identifiable, Hashable, Sendable {
    static let currentSchemaVersion = 1

    var id: UUID
    var schemaVersion: Int
    var name: String
    var createdAt: Date
    var modifiedAt: Date
    var projectType: ForgeProjectType
    var aspectRatio: ForgeAspectRatio
    var targetResolution: ForgeResolution
    var frameRate: Double
    var defaultModels: ForgeModelSelection
    var assets: [ForgeAsset]
    var timeline: ForgeTimeline
    var generationHistory: [ForgeGenerationHistoryEntry]
    var auteur: ForgeAuteurConfiguration
    var auteurRuns: [ForgeAuteurRun]
    var render: ForgeRenderConfiguration
    var extras: [String: String]

    init(
        id: UUID = UUID(),
        schemaVersion: Int = ForgeProject.currentSchemaVersion,
        name: String,
        createdAt: Date = Date(),
        modifiedAt: Date = Date(),
        projectType: ForgeProjectType = .freeform,
        aspectRatio: ForgeAspectRatio = .widescreen,
        targetResolution: ForgeResolution = .hd,
        frameRate: Double = 24,
        defaultModels: ForgeModelSelection = ForgeModelSelection(),
        assets: [ForgeAsset] = [],
        timeline: ForgeTimeline = ForgeTimeline(),
        generationHistory: [ForgeGenerationHistoryEntry] = [],
        auteur: ForgeAuteurConfiguration = ForgeAuteurConfiguration(),
        auteurRuns: [ForgeAuteurRun] = [],
        render: ForgeRenderConfiguration = ForgeRenderConfiguration(),
        extras: [String: String] = [:]
    ) {
        self.id = id
        self.schemaVersion = schemaVersion
        self.name = name
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.projectType = projectType
        self.aspectRatio = aspectRatio
        self.targetResolution = targetResolution
        self.frameRate = frameRate
        self.defaultModels = defaultModels
        self.assets = assets
        self.timeline = timeline
        self.generationHistory = generationHistory
        self.auteur = auteur
        self.auteurRuns = auteurRuns
        self.render = render
        self.extras = extras
        if projectType == .musicVideo {
            self.render.audioDisposition = .sourceMaster
        } else if projectType == .shortFilm {
            self.render.audioDisposition = .generated
        }
    }

    func asset(id: UUID) -> ForgeAsset? {
        assets.first { $0.id == id }
    }

    mutating func upsertAsset(_ asset: ForgeAsset) {
        if let index = assets.firstIndex(where: { $0.id == asset.id }) {
            assets[index] = asset
        } else {
            assets.append(asset)
        }
        modifiedAt = Date()
    }

    mutating func removeAsset(id: UUID) {
        assets.removeAll { $0.id == id }
        modifiedAt = Date()
    }
}

struct ForgeWorkspace: Codable, Sendable {
    var automaticMemoryOptimization: Bool
    var defaultExportCodec: ForgeExportCodec
    var idleUnloadSeconds: TimeInterval
    var preferredPlannerModelID: String?
    var allowExperimentalExternalRuntimes: Bool

    init(
        automaticMemoryOptimization: Bool = false,
        defaultExportCodec: ForgeExportCodec = .h264,
        idleUnloadSeconds: TimeInterval = 180,
        preferredPlannerModelID: String? = nil,
        allowExperimentalExternalRuntimes: Bool = false
    ) {
        self.automaticMemoryOptimization = automaticMemoryOptimization
        self.defaultExportCodec = defaultExportCodec
        self.idleUnloadSeconds = idleUnloadSeconds
        self.preferredPlannerModelID = preferredPlannerModelID
        self.allowExperimentalExternalRuntimes = allowExperimentalExternalRuntimes
    }
}

struct ForgeTranscriptSegment: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var start: ForgeRationalTime
    var end: ForgeRationalTime
    var text: String
    var speakerID: String?
    var confidence: Double?

    init(
        id: UUID = UUID(),
        start: ForgeRationalTime,
        end: ForgeRationalTime,
        text: String,
        speakerID: String? = nil,
        confidence: Double? = nil
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.text = text
        self.speakerID = speakerID
        self.confidence = confidence
    }
}

struct ForgeSpeaker: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var displayName: String?
    var voiceReferenceAssetID: UUID?
}

struct ForgePostProcessStep: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var operation: ForgeEditOperationKind
    var inputAssetID: UUID
    var outputAssetID: UUID?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        operation: ForgeEditOperationKind,
        inputAssetID: UUID,
        outputAssetID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.operation = operation
        self.inputAssetID = inputAssetID
        self.outputAssetID = outputAssetID
        self.createdAt = createdAt
    }
}

enum ForgeEditOperationKind: String, Codable, Sendable {
    case retake
    case relipsync
    case recast
    case repaint
    case outpaint
    case editAnything
    case upscale
    case crop
    case trim
    case denoise
    case colorAdjust
}

enum ForgeResourcePreset: String, Codable, CaseIterable, Sendable {
    case economy
    case balanced
    case quality

    var label: String {
        switch self {
        case .economy: return L10n.forgePresetEconomy
        case .balanced: return L10n.forgePresetBalanced
        case .quality: return L10n.forgePresetQuality
        }
    }
}
