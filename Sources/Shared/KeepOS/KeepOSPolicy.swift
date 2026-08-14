import Foundation

/// Privacy routing + pre-run policy. Local-first unless the task needs the network.
public struct KeepOSPolicy: Sendable {
    public init() {}

    public func privacyRoute(
        task: KeepOSTask,
        project: KeepOSProject?,
        localAvailable: Bool,
        cloudAvailable: Bool
    ) -> KeepOSPrivacyRoute {
        let notes = (project?.policyNotes ?? "").lowercased()
        let localOnly = notes.contains("local-only")
            || notes.contains("local only")
            || notes.contains("private")
            || notes.contains("no-cloud")
            || notes.contains("no cloud")
        let needsWeb = task.requiredCapabilities.contains(.web)
            || task.requiredCapabilities.contains(.research)

        if localOnly || task.riskLevel == .critical {
            return localAvailable ? .local : .blocked
        }
        if needsWeb && cloudAvailable { return .cloud }
        if localAvailable { return .local }
        if cloudAvailable { return .cloud }
        return .blocked
    }

    public func evaluate(
        task: KeepOSTask,
        project: KeepOSProject?,
        autonomy: KeepOSAutonomyLevel,
        localAvailable: Bool,
        cloudAvailable: Bool,
        selectedIsCloud: Bool
    ) -> KeepOSPolicyDecision {
        let route = privacyRoute(
            task: task,
            project: project,
            localAvailable: localAvailable,
            cloudAvailable: cloudAvailable
        )
        if route == .blocked {
            return KeepOSPolicyDecision(
                allowed: false,
                reason: "No allowed model path. Add a local Ollama model, or a cloud key if the project permits it.",
                privacyRoute: .blocked
            )
        }
        if route == .local && selectedIsCloud && (project?.policyNotes.lowercased().contains("local") == true) {
            return KeepOSPolicyDecision(
                allowed: false,
                reason: "This project requires a local model. Switch to Ollama.",
                privacyRoute: .local
            )
        }
        let supervise = (task.riskLevel == .high || task.riskLevel == .critical)
            && autonomy == .autonomous
        return KeepOSPolicyDecision(
            allowed: true,
            reason: route == .local
                ? "Routed locally — data stays on this Mac."
                : "Routed to a cloud model because this task needs the network or no local model is ready.",
            privacyRoute: route,
            requiresSupervision: supervise
        )
    }

    public func fortressSnapshot(protectionLabel: String, deniedCount: Int, netExtActive: Bool) -> String {
        KeepOSJSON.encode([
            "protection": protectionLabel,
            "deniedCount": "\(deniedCount)",
            "netExtActive": netExtActive ? "1" : "0"
        ])
    }
}
