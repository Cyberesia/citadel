import Foundation

enum ForgeJobKind: String, Codable, Sendable {
    case imageGeneration
    case videoGeneration
    case audioGeneration
    case auteurPlanning
    case promptEnhancement
    case analysis
    case export
    case edit
    case thumbnail
    case download

    var isHeavyweight: Bool {
        switch self {
        case .videoGeneration, .imageGeneration, .audioGeneration, .edit, .export:
            return true
        case .auteurPlanning, .promptEnhancement, .analysis, .thumbnail, .download:
            return false
        }
    }
}

enum ForgeJobStatus: String, Codable, Sendable, CaseIterable {
    case queued
    case resolvingModel
    case waitingForResources
    case preparing
    case running
    case postProcessing
    case saving
    case succeeded
    case cancelled
    case failed
    case interrupted

    var isTerminal: Bool {
        switch self {
        case .succeeded, .cancelled, .failed, .interrupted:
            return true
        default:
            return false
        }
    }

    var label: String {
        switch self {
        case .queued: return L10n.forgeJobQueued
        case .resolvingModel: return L10n.forgeJobResolving
        case .waitingForResources: return L10n.forgeWaitingForResources
        case .preparing: return L10n.forgeJobPreparing
        case .running: return L10n.forgeJobRunning
        case .postProcessing: return L10n.forgeJobPostProcessing
        case .saving: return L10n.forgeJobSaving
        case .succeeded: return L10n.forgeJobSucceeded
        case .cancelled: return L10n.forgeJobCancelled
        case .failed: return L10n.forgeJobFailed
        case .interrupted: return L10n.forgeJobInterrupted
        }
    }
}

enum ForgeGenerationStage: String, Codable, Sendable {
    case preparingModel
    case downloading
    case loadingWeights
    case encodingPrompt
    case generating
    case decoding
    case muxingAudio
    case postProcessing
    case saving
    case completed
}

struct ForgeGenerationEvent: Sendable {
    var stage: ForgeGenerationStage
    var progress: Double?
    var status: String
    var currentStep: Int?
    var totalSteps: Int?
    var previewRelativePath: String?

    init(
        stage: ForgeGenerationStage,
        progress: Double? = nil,
        status: String,
        currentStep: Int? = nil,
        totalSteps: Int? = nil,
        previewRelativePath: String? = nil
    ) {
        self.stage = stage
        self.progress = progress
        self.status = status
        self.currentStep = currentStep
        self.totalSteps = totalSteps
        self.previewRelativePath = previewRelativePath
    }
}

struct ForgeJobRecord: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var kind: ForgeJobKind
    var projectID: UUID?
    var providerID: String?
    var modelID: String?
    var requestSummary: String
    var createdAt: Date
    var startedAt: Date?
    var completedAt: Date?
    var progress: Double
    var stage: ForgeGenerationStage?
    var status: ForgeJobStatus
    var logLines: [String]
    var resultAssetIDs: [UUID]
    var errorDescription: String?
    var cancelled: Bool
    var prompt: String?
    var seed: Int?
    var parameters: [String: ForgeParameterValue]
    var shotID: UUID?

    init(
        id: UUID = UUID(),
        kind: ForgeJobKind,
        projectID: UUID? = nil,
        providerID: String? = nil,
        modelID: String? = nil,
        requestSummary: String,
        createdAt: Date = Date(),
        startedAt: Date? = nil,
        completedAt: Date? = nil,
        progress: Double = 0,
        stage: ForgeGenerationStage? = nil,
        status: ForgeJobStatus = .queued,
        logLines: [String] = [],
        resultAssetIDs: [UUID] = [],
        errorDescription: String? = nil,
        cancelled: Bool = false,
        prompt: String? = nil,
        seed: Int? = nil,
        parameters: [String: ForgeParameterValue] = [:],
        shotID: UUID? = nil
    ) {
        self.id = id
        self.kind = kind
        self.projectID = projectID
        self.providerID = providerID
        self.modelID = modelID
        self.requestSummary = requestSummary
        self.createdAt = createdAt
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.progress = progress
        self.stage = stage
        self.status = status
        self.logLines = logLines
        self.resultAssetIDs = resultAssetIDs
        self.errorDescription = errorDescription
        self.cancelled = cancelled
        self.prompt = prompt
        self.seed = seed
        self.parameters = parameters
        self.shotID = shotID
    }
}

enum ForgeJobTransition {
    static let allowed: [ForgeJobStatus: Set<ForgeJobStatus>] = [
        .queued: [.resolvingModel, .cancelled, .interrupted],
        .resolvingModel: [.waitingForResources, .failed, .cancelled, .interrupted],
        .waitingForResources: [.preparing, .failed, .cancelled, .interrupted],
        .preparing: [.running, .failed, .cancelled, .interrupted],
        .running: [.postProcessing, .saving, .failed, .cancelled, .interrupted],
        .postProcessing: [.saving, .failed, .cancelled, .interrupted],
        .saving: [.succeeded, .failed, .cancelled, .interrupted],
        .succeeded: [],
        .cancelled: [],
        .failed: [.queued],
        .interrupted: [.queued]
    ]

    static func canTransition(from: ForgeJobStatus, to: ForgeJobStatus) -> Bool {
        allowed[from]?.contains(to) == true
    }

    static func validate(from: ForgeJobStatus, to: ForgeJobStatus) throws {
        guard canTransition(from: from, to: to) else {
            throw ForgeError.unsupportedTransition(from: from.rawValue, to: to.rawValue)
        }
    }
}

actor ForgeJobQueue {
    private var jobs: [UUID: ForgeJobRecord] = [:]
    private var order: [UUID] = []
    private let storeURL: URL
    private var runningHeavyJobID: UUID?

    init(storeURL: URL) {
        self.storeURL = storeURL
    }

    func restore() throws {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return }
        let data = try Data(contentsOf: storeURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode([ForgeJobRecord].self, from: data)
        jobs = Dictionary(uniqueKeysWithValues: decoded.map { ($0.id, $0) })
        order = decoded.map(\.id)
        for id in order {
            guard var job = jobs[id], !job.status.isTerminal else { continue }
            if job.status == .queued { continue }
            job.status = .interrupted
            job.completedAt = Date()
            job.logLines.append("Interrupted by application restart")
            jobs[id] = job
        }
        runningHeavyJobID = nil
        try persistLocked()
    }

    func snapshot() -> [ForgeJobRecord] {
        order.compactMap { jobs[$0] }
    }

    func job(id: UUID) -> ForgeJobRecord? {
        jobs[id]
    }

    func enqueue(_ job: ForgeJobRecord) throws -> ForgeJobRecord {
        var stored = job
        stored.status = .queued
        jobs[stored.id] = stored
        order.append(stored.id)
        try persistLocked()
        ForgeLog.info(ForgeLog.jobs, "Enqueued \(stored.kind.rawValue) \(stored.id)")
        return stored
    }

    func transition(id: UUID, to status: ForgeJobStatus) throws -> ForgeJobRecord {
        guard var job = jobs[id] else {
            throw ForgeError.invalidInput("Unknown job \(id)")
        }
        try ForgeJobTransition.validate(from: job.status, to: status)
        job.status = status
        if status == .resolvingModel || status == .preparing, job.startedAt == nil {
            job.startedAt = Date()
        }
        if status.isTerminal {
            job.completedAt = Date()
            if runningHeavyJobID == id { runningHeavyJobID = nil }
        }
        jobs[id] = job
        try persistLocked()
        return job
    }

    func update(_ id: UUID, mutate: (inout ForgeJobRecord) -> Void) throws -> ForgeJobRecord {
        guard var job = jobs[id] else {
            throw ForgeError.invalidInput("Unknown job \(id)")
        }
        mutate(&job)
        jobs[id] = job
        try persistLocked()
        return job
    }

    func cancel(id: UUID) throws -> ForgeJobRecord {
        guard var job = jobs[id] else {
            throw ForgeError.invalidInput("Unknown job \(id)")
        }
        job.cancelled = true
        if !job.status.isTerminal {
            try ForgeJobTransition.validate(from: job.status, to: .cancelled)
            job.status = .cancelled
            job.completedAt = Date()
        }
        if runningHeavyJobID == id { runningHeavyJobID = nil }
        jobs[id] = job
        try persistLocked()
        return job
    }

    func retry(id: UUID) throws -> ForgeJobRecord {
        guard var job = jobs[id] else {
            throw ForgeError.invalidInput("Unknown job \(id)")
        }
        try ForgeJobTransition.validate(from: job.status, to: .queued)
        job.status = .queued
        job.cancelled = false
        job.errorDescription = nil
        job.progress = 0
        job.startedAt = nil
        job.completedAt = nil
        job.stage = nil
        jobs[id] = job
        try persistLocked()
        return job
    }

    func removeCompleted() throws {
        let keep = order.filter { jobs[$0]?.status.isTerminal != true || jobs[$0]?.status == .interrupted }
        let drop = Set(order).subtracting(keep)
        for id in drop { jobs.removeValue(forKey: id) }
        order = keep
        try persistLocked()
    }

    func claimHeavyweightIfIdle(jobID: UUID) -> Bool {
        if let running = runningHeavyJobID, running != jobID {
            return false
        }
        runningHeavyJobID = jobID
        return true
    }

    func releaseHeavyweight(jobID: UUID) {
        if runningHeavyJobID == jobID {
            runningHeavyJobID = nil
        }
    }

    private func persistLocked() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let records = snapshot()
        let data = try encoder.encode(records)
        let directory = storeURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temp = directory.appendingPathComponent("jobs.\(UUID().uuidString).tmp")
        try data.write(to: temp, options: .atomic)
        if FileManager.default.fileExists(atPath: storeURL.path) {
            _ = try FileManager.default.replaceItemAt(storeURL, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: storeURL)
        }
    }
}
