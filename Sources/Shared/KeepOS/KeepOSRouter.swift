import Foundation

/// Capability-based agent router using real performance history when available.
struct KeepOSRouter: Sendable {
    init() {}

    func route(
        task: KeepOSTask,
        project: KeepOSProject?,
        availableAgents: [CoworkManagedAgent],
        performance: [KeepOSAgentPerformanceRecord]
    ) -> KeepOSRoutingDecision? {
        guard !availableAgents.isEmpty else { return nil }

        let enabled = availableAgents.filter { $0.enabled != false }
        let candidates = enabled.isEmpty ? availableAgents : enabled

        var best: (agent: CoworkManagedAgent, score: Double, explanation: String)?

        for agent in candidates {
            let score = scoreAgent(
                agent: agent,
                task: task,
                project: project,
                performance: performance
            )
            if best == nil || score.score > best!.score {
                best = (agent, score.score, score.explanation)
            }
        }

        guard let best else { return nil }
        return KeepOSRoutingDecision(
            agentID: best.agent.id,
            modelID: nil,
            explanation: best.explanation,
            score: best.score
        )
    }

    private func scoreAgent(
        agent: CoworkManagedAgent,
        task: KeepOSTask,
        project: KeepOSProject?,
        performance: [KeepOSAgentPerformanceRecord]
    ) -> (score: Double, explanation: String) {
        var score = 0.0
        var reasons: [String] = []

        let agentID = agent.id.lowercased()
        let name = agent.name.lowercased()

        for cap in task.requiredCapabilities {
            if agentMatches(cap, agentID: agentID, name: name, agentType: agent.type) {
                score += 3.0
                reasons.append(capabilityLabel(cap))
            }
        }

        if let preferred = project?.preferredAgentIDs.first(where: { $0 == agent.id }) {
            score += 2.0
            reasons.append("project preference (\(preferred))")
        }

        if let perf = performance.first(where: { $0.agentID == agent.id }) {
            score += perf.successRate * 2.0
            if perf.successCount + perf.failureCount > 0 {
                reasons.append(String(format: "%.0f%% success rate", perf.successRate * 100))
            }
        }

        if agent.health == "healthy" || agent.status == "available" {
            score += 1.0
            reasons.append("healthy")
        } else if agent.health == "unhealthy" || agent.status == "offline" {
            score -= 2.0
            reasons.append("unavailable")
        }

        if task.requiredCapabilities.contains(.code) {
            if name.contains("claude") || agentID.contains("claude") {
                score += 2.5
                reasons.append("coding agent")
            } else if name.contains("codex") || agentID.contains("codex") {
                score += 2.0
                reasons.append("code review agent")
            }
        }

        if task.requiredCapabilities.contains(.research) {
            if name.contains("hermes") || agentID.contains("hermes") {
                score += 2.5
                reasons.append("research agent")
            }
        }

        if task.riskLevel == .high || task.riskLevel == .critical {
            if agent.type == "acp" {
                score += 0.5
                reasons.append("external agent for high-risk task")
            }
        }

        let explanation: String
        if reasons.isEmpty {
            explanation = "Assigned to \(agent.name) as the best available match."
        } else {
            explanation = "Assigned to \(agent.name) because this task requires \(reasons.joined(separator: ", "))."
        }

        return (max(score, 0.1), explanation)
    }

    private func agentMatches(
        _ capability: KeepOSAgentCapability,
        agentID: String,
        name: String,
        agentType: String?
    ) -> Bool {
        switch capability {
        case .code:
            return name.contains("claude") || name.contains("codex") || name.contains("cursor")
                || agentID.contains("claude") || agentID.contains("codex")
        case .research:
            return name.contains("hermes") || name.contains("perplexity") || agentID.contains("hermes")
        case .shell, .files:
            return agentType == "acp" || agentType == "aionrs"
        case .local:
            return name.contains("ollama") || name.contains("mlx") || agentID.contains("local")
        case .mcp:
            return true
        default:
            return true
        }
    }

    private func capabilityLabel(_ cap: KeepOSAgentCapability) -> String {
        switch cap {
        case .code: return "code modification"
        case .research: return "research"
        case .shell: return "shell access"
        case .files: return "filesystem access"
        case .web: return "web access"
        case .local: return "local execution"
        default: return cap.rawValue
        }
    }
}
