import Foundation

public struct KeepOSAgentProfile: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var agentID: String
    public var name: String
    public var modelID: String?
    public var providerID: String?
    public var systemInstructions: String
    public var memoryScope: KeepOSMemoryScope
    public var workspacePath: String?
    public var skillIDs: [String]
    public var mcpIDs: [String]
    public var fallbackModelID: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        agentID: String,
        name: String,
        modelID: String? = nil,
        providerID: String? = nil,
        systemInstructions: String = "",
        memoryScope: KeepOSMemoryScope = .profile,
        workspacePath: String? = nil,
        skillIDs: [String] = [],
        mcpIDs: [String] = [],
        fallbackModelID: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.agentID = agentID
        self.name = name
        self.modelID = modelID
        self.providerID = providerID
        self.systemInstructions = systemInstructions
        self.memoryScope = memoryScope
        self.workspacePath = workspacePath
        self.skillIDs = skillIDs
        self.mcpIDs = mcpIDs
        self.fallbackModelID = fallbackModelID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct KeepOSModelCandidate: Sendable {
    public var modelID: String
    public var providerID: String
    public var title: String
    public var isLocal: Bool
    public var supportsTools: Bool
    public var contextWindow: Int?

    public init(
        modelID: String,
        providerID: String,
        title: String,
        isLocal: Bool,
        supportsTools: Bool,
        contextWindow: Int? = nil
    ) {
        self.modelID = modelID
        self.providerID = providerID
        self.title = title
        self.isLocal = isLocal
        self.supportsTools = supportsTools
        self.contextWindow = contextWindow
    }
}

public struct KeepOSModelRoute: Sendable, Equatable {
    public var modelID: String
    public var providerID: String
    public var profile: KeepOSRoutingProfile
    public var reasons: [String]

    public var explanation: String {
        "Selected \(modelID) because:\n" + reasons.map { "• \($0)" }.joined(separator: "\n")
    }
}

/// Routes a task to a model. Distinct from agent routing.
public struct KeepOSModelRouter: Sendable {
    public init() {}

    public func route(
        task: KeepOSTask,
        project: KeepOSProject?,
        profile: KeepOSRoutingProfile,
        candidates: [KeepOSModelCandidate],
        sensitive: Bool
    ) -> KeepOSModelRoute? {
        guard !candidates.isEmpty else { return nil }

        var scored: [(KeepOSModelCandidate, Double, [String])] = []
        for candidate in candidates {
            var score = 1.0
            var reasons: [String] = []
            if candidate.supportsTools || task.toolRequirements.isEmpty {
                score += 1.5
                if candidate.supportsTools { reasons.append("required tools are supported") }
            } else {
                score -= 3.0
                reasons.append("tools are required and this model cannot call them")
            }
            switch profile {
            case .localFirst:
                if candidate.isLocal {
                    score += 4.0
                    reasons.append("local-first policy is active")
                } else {
                    score -= 2.0
                }
            case .bestQuality:
                if !candidate.isLocal {
                    score += 2.0
                    reasons.append("best-quality prefers a capable hosted model")
                }
            case .fast, .cheapest:
                if candidate.isLocal {
                    score += 2.5
                    reasons.append(profile == .fast ? "local models have lower latency" : "local models have no usage cost")
                }
            case .balanced:
                if candidate.isLocal { score += 1.0 }
                reasons.append("balanced profile")
            }
            if sensitive {
                if candidate.isLocal {
                    score += 3.0
                    reasons.append("task contains confidential or local-only material")
                } else {
                    score -= 4.0
                    reasons.append("cloud would leave the device")
                }
            }
            if let notes = project?.policyNotes.lowercased(), notes.contains("local"), !candidate.isLocal {
                score -= 5.0
                reasons.append("project policy requires local execution")
            }
            scored.append((candidate, score, reasons))
        }

        scored.sort { $0.1 > $1.1 }
        guard let best = scored.first, best.1 > 0 else { return nil }
        let reasons = best.2.isEmpty ? ["it was the only compatible candidate"] : best.2
        return KeepOSModelRoute(
            modelID: best.0.modelID,
            providerID: best.0.providerID,
            profile: profile,
            reasons: reasons
        )
    }
}
