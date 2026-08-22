import Foundation

public struct KeepOSVerticalApp: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var icon: String
    public var description: String
    public var pipelines: [KeepOSPipelineTemplate]
    public var requiredCapabilities: [KeepOSAgentCapability]
    public var navigationID: String

    public init(
        id: String,
        name: String,
        icon: String,
        description: String,
        pipelines: [KeepOSPipelineTemplate] = [],
        requiredCapabilities: [KeepOSAgentCapability] = [],
        navigationID: String
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.description = description
        self.pipelines = pipelines
        self.requiredCapabilities = requiredCapabilities
        self.navigationID = navigationID
    }
}

public struct KeepOSPipelineTemplate: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var stages: [String]

    public init(id: String, name: String, stages: [String]) {
        self.id = id
        self.name = name
        self.stages = stages
    }
}

public enum KeepOSPipelineStageStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case running
    case done
    case locked
    case failed
}

public struct KeepOSPipelineStage: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var status: KeepOSPipelineStageStatus
    public var artifactPath: String
    public var locked: Bool

    public init(
        id: String,
        title: String,
        status: KeepOSPipelineStageStatus = .pending,
        artifactPath: String = "",
        locked: Bool = false
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.artifactPath = artifactPath
        self.locked = locked
    }
}

public struct KeepOSPipelineRun: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var verticalID: String
    public var templateID: String
    public var title: String
    public var stages: [KeepOSPipelineStage]
    public var createdAt: Date
    public var updatedAt: Date
    public var runID: UUID?

    public init(
        id: UUID = UUID(),
        verticalID: String,
        templateID: String,
        title: String,
        stages: [KeepOSPipelineStage],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        runID: UUID? = nil
    ) {
        self.id = id
        self.verticalID = verticalID
        self.templateID = templateID
        self.title = title
        self.stages = stages
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.runID = runID
    }

    public mutating func rerun(stageID: String) {
        guard let index = stages.firstIndex(where: { $0.id == stageID }) else { return }
        guard !stages[index].locked else { return }
        stages[index].status = .pending
        updatedAt = Date()
    }

    public mutating func lock(stageID: String, locked: Bool) {
        guard let index = stages.firstIndex(where: { $0.id == stageID }) else { return }
        stages[index].locked = locked
        if locked { stages[index].status = .locked }
        updatedAt = Date()
    }
}

public enum KeepOSVerticalRegistry {
    public static let all: [KeepOSVerticalApp] = [
        KeepOSVerticalApp(
            id: "research-content",
            name: "Research",
            icon: "magnifyingglass",
            description: "Search data → opportunities → research → content → artifact.",
            pipelines: [
                KeepOSPipelineTemplate(
                    id: "research-article",
                    name: "Research article",
                    stages: ["Data", "Opportunity", "Research", "Draft", "Review", "Artifact", "Deploy"]
                )
            ],
            requiredCapabilities: [.research, .web],
            navigationID: "research"
        ),
        KeepOSVerticalApp(
            id: "video-director",
            name: "Director",
            icon: "film",
            description: "Brief → research → script → presenter → B-roll → render. Uses Forge.",
            pipelines: [
                KeepOSPipelineTemplate(id: "explainer", name: "Explainer", stages: ["Brief", "Research", "Script", "Presenter", "B-roll", "Edit", "Output"]),
                KeepOSPipelineTemplate(id: "presenter", name: "Presenter video", stages: ["Brief", "Script", "Presenter", "Edit", "Output"]),
                KeepOSPipelineTemplate(id: "social", name: "Short social", stages: ["Brief", "Script", "B-roll", "Output"])
            ],
            requiredCapabilities: [.image, .voice],
            navigationID: "director"
        ),
        KeepOSVerticalApp(
            id: "agent-factory",
            name: "Factory",
            icon: "hammer",
            description: "Describe a small utility, pick a coding harness, build into a workspace.",
            pipelines: [
                KeepOSPipelineTemplate(id: "utility", name: "Utility", stages: ["Describe", "Harness", "Build", "Preview", "Save"])
            ],
            requiredCapabilities: [.code, .shell],
            navigationID: "factory"
        )
    ]
}

public struct KeepOSOpportunity: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var query: String
    public var reason: String
    public var category: String
    public var impressions: Int?
    public var clicks: Int?
    public var ctr: Double?
    public var position: Double?
    public var priority: KeepOSPriority

    public init(
        id: UUID = UUID(),
        query: String,
        reason: String,
        category: String,
        impressions: Int? = nil,
        clicks: Int? = nil,
        ctr: Double? = nil,
        position: Double? = nil,
        priority: KeepOSPriority = .normal
    ) {
        self.id = id
        self.query = query
        self.reason = reason
        self.category = category
        self.impressions = impressions
        self.clicks = clicks
        self.ctr = ctr
        self.position = position
        self.priority = priority
    }
}

public struct KeepOSSearchRow: Sendable {
    public var query: String
    public var page: String
    public var impressions: Int
    public var clicks: Int
    public var ctr: Double
    public var position: Double

    public init(query: String, page: String = "", impressions: Int, clicks: Int, ctr: Double, position: Double) {
        self.query = query
        self.page = page
        self.impressions = impressions
        self.clicks = clicks
        self.ctr = ctr
        self.position = position
    }
}

public struct KeepOSOpportunityEngine: Sendable {
    public init() {}

    public func analyze(_ rows: [KeepOSSearchRow]) -> [KeepOSOpportunity] {
        rows.compactMap { row in
            if row.impressions >= 100 && row.clicks < max(5, row.impressions / 50) {
                return KeepOSOpportunity(
                    query: row.query,
                    reason: "High impressions, low clicks",
                    category: "HIGH_IMPRESSIONS_LOW_CLICKS",
                    impressions: row.impressions,
                    clicks: row.clicks,
                    ctr: row.ctr,
                    position: row.position,
                    priority: .high
                )
            }
            if row.position > 4 && row.position <= 15 && row.impressions >= 20 {
                return KeepOSOpportunity(
                    query: row.query,
                    reason: "Striking distance — already ranking on page 1–2",
                    category: "STRIKING_DISTANCE",
                    impressions: row.impressions,
                    clicks: row.clicks,
                    ctr: row.ctr,
                    position: row.position,
                    priority: .normal
                )
            }
            if row.ctr < 0.02 && row.impressions >= 50 {
                return KeepOSOpportunity(
                    query: row.query,
                    reason: "Low CTR",
                    category: "LOW_CTR",
                    impressions: row.impressions,
                    clicks: row.clicks,
                    ctr: row.ctr,
                    position: row.position
                )
            }
            return nil
        }
    }
}
