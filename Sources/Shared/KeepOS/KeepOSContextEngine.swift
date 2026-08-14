import Foundation

/// Retrieves project-scoped memories and formats them as prompt context.
public struct KeepOSContextEngine: Sendable {
    public init() {}

    public func relevantMemories(
        for task: KeepOSTask,
        project: KeepOSProject?,
        memories: [KeepOSMemory],
        limit: Int = 8
    ) -> [KeepOSMemory] {
        let scoped = memories.filter { memory in
            guard !memory.forgotten else { return false }
            if memory.pinned { return true }
            if let projectID = task.projectID, memory.projectID == projectID { return true }
            if let goalID = task.goalID, memory.goalID == goalID { return true }
            if memory.projectID == nil && memory.goalID == nil { return memory.tier == .longTerm }
            return false
        }

        let needles = tokens(from: [task.title, task.requirements, project?.objective ?? ""].joined(separator: " "))
        let ranked = scoped.sorted { lhs, rhs in
            if lhs.pinned != rhs.pinned { return lhs.pinned }
            let ls = score(memory: lhs, needles: needles)
            let rs = score(memory: rhs, needles: needles)
            if ls != rs { return ls > rs }
            return lhs.updatedAt > rhs.updatedAt
        }
        return Array(ranked.prefix(limit))
    }

    public func search(query: String, memories: [KeepOSMemory], limit: Int = 20) -> [KeepOSMemory] {
        let needles = tokens(from: query)
        guard !needles.isEmpty else {
            return Array(memories.filter { !$0.forgotten }.prefix(limit))
        }
        return memories
            .filter { !$0.forgotten }
            .map { ($0, score(memory: $0, needles: needles)) }
            .filter { $0.1 > 0 || $0.0.pinned }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }

    public func promptBlock(memories: [KeepOSMemory]) -> String {
        guard !memories.isEmpty else { return "" }
        let lines = memories.enumerated().map { index, memory in
            let pin = memory.pinned ? " [pinned]" : ""
            return "\(index + 1). (\(memory.type.rawValue)/\(memory.tier.rawValue)\(pin)) \(memory.content)"
        }
        return """

        ## Citadel memory
        Use these durable facts. Cite provenance if you rely on them.
        \(lines.joined(separator: "\n"))
        """
    }

    public func extractFromAssistantReply(
        _ text: String,
        task: KeepOSTask,
        conversationID: String?
    ) -> KeepOSMemory? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 40 else { return nil }
        let snippet = String(trimmed.prefix(600))
        return KeepOSMemory(
            type: .conversation,
            tier: .episodic,
            content: snippet,
            source: "run_completion",
            provenanceJSON: KeepOSJSON.encode([
                "taskID": task.id.uuidString,
                "conversationID": conversationID ?? "",
                "title": task.title
            ]),
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            conversationID: conversationID,
            tags: ["run", task.title]
        )
    }

    private func score(memory: KeepOSMemory, needles: Set<String>) -> Int {
        guard !needles.isEmpty else { return memory.pinned ? 2 : 0 }
        let hay = tokens(from: memory.content + " " + memory.tags.joined(separator: " "))
        return needles.intersection(hay).count + (memory.pinned ? 3 : 0)
    }

    private func tokens(from text: String) -> Set<String> {
        let parts = text.lowercased().split { !$0.isLetter && !$0.isNumber }
        return Set(parts.map(String.init).filter { $0.count > 2 })
    }
}
