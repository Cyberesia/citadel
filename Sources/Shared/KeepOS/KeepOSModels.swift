import Foundation

// MARK: - Autonomy & Status

public enum KeepOSAutonomyLevel: String, Codable, CaseIterable, Sendable {
    case manual
    case assisted
    case supervised
    case autonomous
}

public enum KeepOSTaskStatus: String, Codable, CaseIterable, Sendable {
    case backlog
    case ready
    case running
    case waiting
    case review
    case done
    case failed
    case cancelled
}

public enum KeepOSGoalStatus: String, Codable, CaseIterable, Sendable {
    case draft
    case planning
    case active
    case paused
    case completed
    case failed
    case cancelled
}

public enum KeepOSRunStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case preparing
    case autonomous
    case working
    case running
    case waiting
    case verifying
    case gateFailed
    case needsUser
    case paused
    case interrupted
    case recoverable
    case completed
    case failed
    case cancelled

    public var isActive: Bool {
        switch self {
        case .pending, .preparing, .autonomous, .working, .running, .waiting, .verifying, .gateFailed, .paused, .interrupted, .recoverable:
            return true
        case .needsUser, .completed, .failed, .cancelled:
            return false
        }
    }

    public var isTerminal: Bool {
        switch self {
        case .completed, .failed, .cancelled:
            return true
        default:
            return false
        }
    }
}

public enum KeepOSExecutionMode: String, Codable, CaseIterable, Sendable {
    case interactive
    case autonomous
    case workflow
    case team
    case ensemble
}

public enum KeepOSMemoryScope: String, Codable, CaseIterable, Sendable {
    case shared
    case profile
    case project
    case none
}

public enum KeepOSRoutingProfile: String, Codable, CaseIterable, Sendable {
    case bestQuality
    case balanced
    case localFirst
    case fast
    case cheapest
}

public enum KeepOSAutonomyPreset: String, Codable, CaseIterable, Sendable {
    case supervised
    case trustedWorkspace
    case localOnly
    case researchOnly
    case fullProject

    public var autonomyLevel: KeepOSAutonomyLevel {
        switch self {
        case .supervised: return .supervised
        case .trustedWorkspace, .localOnly, .researchOnly, .fullProject: return .autonomous
        }
    }

    public var policyNotes: String {
        switch self {
        case .supervised: return ""
        case .trustedWorkspace: return "trusted-workspace"
        case .localOnly: return "local-only"
        case .researchOnly: return "research-only local-first"
        case .fullProject: return "full-project"
        }
    }
}

public enum KeepOSHarnessCapability: String, Codable, CaseIterable, Sendable {
    case shell
    case filesystem
    case git
    case patch
    case toolCalls
    case mcp
    case sessionResume
    case backgroundExecution
    case streaming
    case subagents
    case browser
}

public enum KeepOSModelCapability: String, Codable, CaseIterable, Sendable {
    case text
    case vision
    case reasoning
    case toolCalling
    case context
    case code
    case structuredOutput
    case audio
}

public enum KeepOSModelPurpose: String, Codable, CaseIterable, Sendable {
    case mainReasoning
    case auxiliary
    case summarization
    case embeddings
    case vision
    case verification
    case ensemble
}

public enum KeepOSPriority: String, Codable, CaseIterable, Sendable {
    case low
    case normal
    case high
    case critical
}

public enum KeepOSRiskLevel: String, Codable, CaseIterable, Sendable {
    case low
    case medium
    case high
    case critical
}

public enum KeepOSVerificationStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case running
    case passed
    case failed
    case skipped
    case unavailable
}

public enum KeepOSMemoryType: String, Codable, CaseIterable, Sendable {
    case profile
    case project
    case people
    case decision
    case fact
    case preference
    case procedure
    case conversation
    case task
    case artifact
    case event
    case insight
    case journal
}

public enum KeepOSMemoryTier: String, Codable, CaseIterable, Sendable {
    case raw
    case working
    case longTerm
    case episodic
    case semantic
    case procedural
}

public enum KeepOSArtifactType: String, Codable, CaseIterable, Sendable {
    case markdown
    case sourceCode
    case application
    case patch
    case image
    case video
    case pdf
    case spreadsheet
    case presentation
    case dataset
    case report
    case audio
    case website
    case archive
    case other
}

public enum KeepOSAttentionKind: String, Codable, CaseIterable, Sendable {
    case approval
    case clarification
    case review
    case conflict
    case credential
    case securityWarning
    case budget
    case failedVerification
    case agentBlocked
}

public enum KeepOSEventCategory: String, Codable, CaseIterable, Sendable {
    case system
    case agent
    case task
    case goal
    case project
    case memory
    case artifact
    case workflow
    case security
    case approval
    case routing
    case verification
}

public enum KeepOSAgentCapability: String, Codable, CaseIterable, Sendable {
    case chat
    case code
    case files
    case shell
    case web
    case research
    case mcp
    case vision
    case image
    case voice
    case local
    case background
    case subagents
}

// MARK: - Domain Entities

public struct KeepOSProject: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var objective: String
    public var instructions: String
    public var workspacePath: String?
    public var preferredAgentIDs: [String]
    public var preferredModelIDs: [String]
    public var allowedToolIDs: [String]
    public var budgetDaily: Double?
    public var budgetCurrency: String
    public var policyNotes: String
    public var tags: [String]
    public var createdAt: Date
    public var updatedAt: Date
    public var archived: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        objective: String = "",
        instructions: String = "",
        workspacePath: String? = nil,
        preferredAgentIDs: [String] = [],
        preferredModelIDs: [String] = [],
        allowedToolIDs: [String] = [],
        budgetDaily: Double? = nil,
        budgetCurrency: String = "CHF",
        policyNotes: String = "",
        tags: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.objective = objective
        self.instructions = instructions
        self.workspacePath = workspacePath
        self.preferredAgentIDs = preferredAgentIDs
        self.preferredModelIDs = preferredModelIDs
        self.allowedToolIDs = allowedToolIDs
        self.budgetDaily = budgetDaily
        self.budgetCurrency = budgetCurrency
        self.policyNotes = policyNotes
        self.tags = tags
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archived = archived
    }
}

public struct KeepOSGoal: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var projectID: UUID?
    public var objective: String
    public var context: String
    public var constraints: String
    public var desiredOutputs: String
    public var deadline: Date?
    public var priority: KeepOSPriority
    public var budget: Double?
    public var budgetCurrency: String
    public var preferredAgentIDs: [String]
    public var autonomy: KeepOSAutonomyLevel
    public var status: KeepOSGoalStatus
    public var createdAt: Date
    public var updatedAt: Date
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        projectID: UUID? = nil,
        objective: String,
        context: String = "",
        constraints: String = "",
        desiredOutputs: String = "",
        deadline: Date? = nil,
        priority: KeepOSPriority = .normal,
        budget: Double? = nil,
        budgetCurrency: String = "CHF",
        preferredAgentIDs: [String] = [],
        autonomy: KeepOSAutonomyLevel = .supervised,
        status: KeepOSGoalStatus = .draft,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.projectID = projectID
        self.objective = objective
        self.context = context
        self.constraints = constraints
        self.desiredOutputs = desiredOutputs
        self.deadline = deadline
        self.priority = priority
        self.budget = budget
        self.budgetCurrency = budgetCurrency
        self.preferredAgentIDs = preferredAgentIDs
        self.autonomy = autonomy
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
    }
}

public struct KeepOSTask: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var goalID: UUID?
    public var projectID: UUID?
    public var parentTaskID: UUID?
    public var title: String
    public var requirements: String
    public var expectedOutput: String
    public var dependencyIDs: [UUID]
    public var complexity: Int
    public var requiredCapabilities: [KeepOSAgentCapability]
    public var recommendedAgentID: String?
    public var recommendedModelID: String?
    public var assignedAgentID: String?
    public var routingExplanation: String?
    public var toolRequirements: [String]
    public var riskLevel: KeepOSRiskLevel
    public var verificationMethod: String
    public var status: KeepOSTaskStatus
    public var priority: KeepOSPriority
    public var sortOrder: Int
    public var conversationID: String?
    public var runID: UUID?
    public var createdAt: Date
    public var updatedAt: Date
    public var startedAt: Date?
    public var completedAt: Date?
    public var executionMode: KeepOSExecutionMode
    public var completionContract: [KeepOSContractItem]

    public init(
        id: UUID = UUID(),
        goalID: UUID? = nil,
        projectID: UUID? = nil,
        parentTaskID: UUID? = nil,
        title: String,
        requirements: String = "",
        expectedOutput: String = "",
        dependencyIDs: [UUID] = [],
        complexity: Int = 1,
        requiredCapabilities: [KeepOSAgentCapability] = [],
        recommendedAgentID: String? = nil,
        recommendedModelID: String? = nil,
        assignedAgentID: String? = nil,
        routingExplanation: String? = nil,
        toolRequirements: [String] = [],
        riskLevel: KeepOSRiskLevel = .low,
        verificationMethod: String = "",
        status: KeepOSTaskStatus = .backlog,
        priority: KeepOSPriority = .normal,
        sortOrder: Int = 0,
        conversationID: String? = nil,
        runID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        startedAt: Date? = nil,
        completedAt: Date? = nil,
        executionMode: KeepOSExecutionMode = .interactive,
        completionContract: [KeepOSContractItem] = []
    ) {
        self.id = id
        self.goalID = goalID
        self.projectID = projectID
        self.parentTaskID = parentTaskID
        self.title = title
        self.requirements = requirements
        self.expectedOutput = expectedOutput
        self.dependencyIDs = dependencyIDs
        self.complexity = complexity
        self.requiredCapabilities = requiredCapabilities
        self.recommendedAgentID = recommendedAgentID
        self.recommendedModelID = recommendedModelID
        self.assignedAgentID = assignedAgentID
        self.routingExplanation = routingExplanation
        self.toolRequirements = toolRequirements
        self.riskLevel = riskLevel
        self.verificationMethod = verificationMethod
        self.status = status
        self.priority = priority
        self.sortOrder = sortOrder
        self.conversationID = conversationID
        self.runID = runID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.executionMode = executionMode
        self.completionContract = completionContract
    }
}

public struct KeepOSRunStep: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var at: Date
    public var name: String
    public var detail: String

    public init(id: UUID = UUID(), at: Date = Date(), name: String, detail: String = "") {
        self.id = id
        self.at = at
        self.name = name
        self.detail = detail
    }
}

public enum KeepOSPrivacyRoute: String, Codable, CaseIterable, Sendable {
    case local
    case cloud
    case blocked
}

public struct KeepOSRun: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var goalID: UUID?
    public var projectID: UUID?
    public var agentID: String?
    public var conversationID: String?
    public var status: KeepOSRunStatus
    public var startedAt: Date
    public var endedAt: Date?
    public var summary: String
    public var modelID: String?
    public var verificationStatus: KeepOSVerificationStatus
    public var timeline: [KeepOSRunStep]
    public var fortressSnapshotJSON: String
    public var privacyRoute: KeepOSPrivacyRoute?
    public var parentRunID: UUID?
    public var autonomous: KeepOSAutonomousPayload

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        goalID: UUID? = nil,
        projectID: UUID? = nil,
        agentID: String? = nil,
        conversationID: String? = nil,
        status: KeepOSRunStatus = .pending,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        summary: String = "",
        modelID: String? = nil,
        verificationStatus: KeepOSVerificationStatus = .pending,
        timeline: [KeepOSRunStep] = [],
        fortressSnapshotJSON: String = "{}",
        privacyRoute: KeepOSPrivacyRoute? = nil,
        parentRunID: UUID? = nil,
        autonomous: KeepOSAutonomousPayload = KeepOSAutonomousPayload()
    ) {
        self.id = id
        self.taskID = taskID
        self.goalID = goalID
        self.projectID = projectID
        self.agentID = agentID
        self.conversationID = conversationID
        self.status = status
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.summary = summary
        self.modelID = modelID
        self.verificationStatus = verificationStatus
        self.timeline = timeline
        self.fortressSnapshotJSON = fortressSnapshotJSON
        self.privacyRoute = privacyRoute
        self.parentRunID = parentRunID
        self.autonomous = autonomous
    }

    public mutating func appendStep(_ name: String, detail: String = "") {
        timeline.append(KeepOSRunStep(name: name, detail: detail))
        autonomous.lastActivity = Date()
        autonomous.currentStep = name
    }
}

public struct KeepOSWorkflow: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var projectID: UUID?
    public var goalID: UUID?
    public var createdAt: Date
    public var updatedAt: Date
    public var definitionJSON: String
    public var version: Int
    public var sourcePrompt: String

    public init(
        id: UUID = UUID(),
        name: String,
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        definitionJSON: String = "{}",
        version: Int = 1,
        sourcePrompt: String = ""
    ) {
        self.id = id
        self.name = name
        self.projectID = projectID
        self.goalID = goalID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.definitionJSON = definitionJSON
        self.version = version
        self.sourcePrompt = sourcePrompt
    }
}

public struct KeepOSWorkflowStep: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var workflowID: UUID
    public var taskID: UUID?
    public var title: String
    public var sortOrder: Int
    public var status: KeepOSTaskStatus

    public init(
        id: UUID = UUID(),
        workflowID: UUID,
        taskID: UUID? = nil,
        title: String,
        sortOrder: Int = 0,
        status: KeepOSTaskStatus = .backlog
    ) {
        self.id = id
        self.workflowID = workflowID
        self.taskID = taskID
        self.title = title
        self.sortOrder = sortOrder
        self.status = status
    }
}

public struct KeepOSThread: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var projectID: UUID?
    public var goalID: UUID?
    public var conversationIDs: [String]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        conversationIDs: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.projectID = projectID
        self.goalID = goalID
        self.conversationIDs = conversationIDs
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct KeepOSPolicyDecision: Equatable, Sendable {
    public var allowed: Bool
    public var reason: String
    public var privacyRoute: KeepOSPrivacyRoute
    public var requiresSupervision: Bool

    public init(
        allowed: Bool,
        reason: String,
        privacyRoute: KeepOSPrivacyRoute,
        requiresSupervision: Bool = false
    ) {
        self.allowed = allowed
        self.reason = reason
        self.privacyRoute = privacyRoute
        self.requiresSupervision = requiresSupervision
    }
}

public struct KeepOSVerificationResult: Equatable, Sendable {
    public var status: KeepOSVerificationStatus
    public var summary: String

    public init(status: KeepOSVerificationStatus, summary: String) {
        self.status = status
        self.summary = summary
    }
}

public struct KeepOSMemory: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var type: KeepOSMemoryType
    public var tier: KeepOSMemoryTier
    public var content: String
    public var source: String
    public var confidence: Double
    public var provenanceJSON: String
    public var projectID: UUID?
    public var goalID: UUID?
    public var taskID: UUID?
    public var agentID: String?
    public var conversationID: String?
    public var artifactID: UUID?
    public var tags: [String]
    public var validFrom: Date?
    public var validUntil: Date?
    public var supersededBy: UUID?
    public var forgotten: Bool
    public var pinned: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        type: KeepOSMemoryType,
        tier: KeepOSMemoryTier = .longTerm,
        content: String,
        source: String = "",
        confidence: Double = 1.0,
        provenanceJSON: String = "{}",
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        taskID: UUID? = nil,
        agentID: String? = nil,
        conversationID: String? = nil,
        artifactID: UUID? = nil,
        tags: [String] = [],
        validFrom: Date? = nil,
        validUntil: Date? = nil,
        supersededBy: UUID? = nil,
        forgotten: Bool = false,
        pinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.tier = tier
        self.content = content
        self.source = source
        self.confidence = confidence
        self.provenanceJSON = provenanceJSON
        self.projectID = projectID
        self.goalID = goalID
        self.taskID = taskID
        self.agentID = agentID
        self.conversationID = conversationID
        self.artifactID = artifactID
        self.tags = tags
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.supersededBy = supersededBy
        self.forgotten = forgotten
        self.pinned = pinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct KeepOSArtifact: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var type: KeepOSArtifactType
    public var title: String
    public var path: String?
    public var content: String?
    public var creatorAgentID: String?
    public var projectID: UUID?
    public var goalID: UUID?
    public var taskID: UUID?
    public var runID: UUID?
    public var version: Int
    public var parentArtifactID: UUID?
    public var verificationStatus: KeepOSVerificationStatus
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        type: KeepOSArtifactType,
        title: String,
        path: String? = nil,
        content: String? = nil,
        creatorAgentID: String? = nil,
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        taskID: UUID? = nil,
        runID: UUID? = nil,
        version: Int = 1,
        parentArtifactID: UUID? = nil,
        verificationStatus: KeepOSVerificationStatus = .pending,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.path = path
        self.content = content
        self.creatorAgentID = creatorAgentID
        self.projectID = projectID
        self.goalID = goalID
        self.taskID = taskID
        self.runID = runID
        self.version = version
        self.parentArtifactID = parentArtifactID
        self.verificationStatus = verificationStatus
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct KeepOSAttentionItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var kind: KeepOSAttentionKind
    public var title: String
    public var detail: String
    public var consequence: String
    public var recommendedAction: String
    public var projectID: UUID?
    public var goalID: UUID?
    public var taskID: UUID?
    public var conversationID: String?
    public var confirmationCallID: String?
    public var resolved: Bool
    public var createdAt: Date
    public var resolvedAt: Date?

    public init(
        id: UUID = UUID(),
        kind: KeepOSAttentionKind,
        title: String,
        detail: String = "",
        consequence: String = "",
        recommendedAction: String = "",
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        taskID: UUID? = nil,
        conversationID: String? = nil,
        confirmationCallID: String? = nil,
        resolved: Bool = false,
        createdAt: Date = Date(),
        resolvedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.consequence = consequence
        self.recommendedAction = recommendedAction
        self.projectID = projectID
        self.goalID = goalID
        self.taskID = taskID
        self.conversationID = conversationID
        self.confirmationCallID = confirmationCallID
        self.resolved = resolved
        self.createdAt = createdAt
        self.resolvedAt = resolvedAt
    }
}

public struct KeepOSEvent: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var category: KeepOSEventCategory
    public var name: String
    public var detail: String
    public var projectID: UUID?
    public var goalID: UUID?
    public var taskID: UUID?
    public var runID: UUID?
    public var agentID: String?
    public var conversationID: String?
    public var metadataJSON: String
    public var timestamp: Date

    public init(
        id: UUID = UUID(),
        category: KeepOSEventCategory,
        name: String,
        detail: String = "",
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        taskID: UUID? = nil,
        runID: UUID? = nil,
        agentID: String? = nil,
        conversationID: String? = nil,
        metadataJSON: String = "{}",
        timestamp: Date = Date()
    ) {
        self.id = id
        self.category = category
        self.name = name
        self.detail = detail
        self.projectID = projectID
        self.goalID = goalID
        self.taskID = taskID
        self.runID = runID
        self.agentID = agentID
        self.conversationID = conversationID
        self.metadataJSON = metadataJSON
        self.timestamp = timestamp
    }
}

// MARK: - Routing

public struct KeepOSRoutingDecision: Codable, Equatable, Sendable {
    public var agentID: String
    public var modelID: String?
    public var explanation: String
    public var score: Double

    public init(agentID: String, modelID: String? = nil, explanation: String, score: Double = 1.0) {
        self.agentID = agentID
        self.modelID = modelID
        self.explanation = explanation
        self.score = score
    }
}

public struct KeepOSAgentPerformanceRecord: Codable, Equatable, Sendable {
    public var agentID: String
    public var taskType: String
    public var successCount: Int
    public var failureCount: Int
    public var totalRetries: Int
    public var totalDuration: TimeInterval
    public var verificationFailures: Int
    public var totalCost: Double
    public var userInterventions: Int
    public var updatedAt: Date

    public var successRate: Double {
        let total = successCount + failureCount
        guard total > 0 else { return 0 }
        return Double(successCount) / Double(total)
    }

    public init(
        agentID: String,
        taskType: String = "general",
        successCount: Int = 0,
        failureCount: Int = 0,
        totalRetries: Int = 0,
        totalDuration: TimeInterval = 0,
        verificationFailures: Int = 0,
        totalCost: Double = 0,
        userInterventions: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.agentID = agentID
        self.taskType = taskType
        self.successCount = successCount
        self.failureCount = failureCount
        self.totalRetries = totalRetries
        self.totalDuration = totalDuration
        self.verificationFailures = verificationFailures
        self.totalCost = totalCost
        self.userInterventions = userInterventions
        self.updatedAt = updatedAt
    }
}

// MARK: - JSON helpers

enum KeepOSJSON {
    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    static func encode<T: Encodable>(_ value: T) -> String {
        (try? String(data: encoder.encode(value), encoding: .utf8)) ?? "[]"
    }

    static func decode<T: Decodable>(_ type: T.Type, from string: String?) -> T? {
        guard let string, let data = string.data(using: .utf8) else { return nil }
        return try? decoder.decode(type, from: data)
    }
}
