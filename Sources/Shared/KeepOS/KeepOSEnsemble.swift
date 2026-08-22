import Foundation

public enum KeepOSEnsembleMode: String, Codable, CaseIterable, Sendable {
    case parallel
    case vote
    case judge
    case critique
    case synthesis
}

public struct KeepOSEnsemble: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var modelIDs: [String]
    public var judgeModelID: String?
    public var synthesisModelID: String?
    public var mode: KeepOSEnsembleMode
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        modelIDs: [String],
        judgeModelID: String? = nil,
        synthesisModelID: String? = nil,
        mode: KeepOSEnsembleMode = .synthesis,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.modelIDs = modelIDs
        self.judgeModelID = judgeModelID
        self.synthesisModelID = synthesisModelID
        self.mode = mode
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct KeepOSEnsembleMemberResult: Codable, Equatable, Sendable, Identifiable {
    public var id: String { modelID }
    public var modelID: String
    public var output: String
}

public struct KeepOSEnsembleResult: Codable, Equatable, Sendable {
    public var members: [KeepOSEnsembleMemberResult]
    public var finalOutput: String
    public var mode: KeepOSEnsembleMode
}

public protocol KeepOSModelInvoking: Sendable {
    func complete(modelID: String, prompt: String) async throws -> String
}

/// Multiple models on one problem. Distinct from Teams (persistent workers).
public struct KeepOSEnsembleEngine: Sendable {
    public init() {}

    public func run(
        ensemble: KeepOSEnsemble,
        prompt: String,
        invoker: KeepOSModelInvoking
    ) async throws -> KeepOSEnsembleResult {
        var members: [KeepOSEnsembleMemberResult] = []
        for modelID in ensemble.modelIDs {
            let output = try await invoker.complete(modelID: modelID, prompt: prompt)
            members.append(KeepOSEnsembleMemberResult(modelID: modelID, output: output))
        }
        let final = synthesize(members: members, mode: ensemble.mode)
        return KeepOSEnsembleResult(members: members, finalOutput: final, mode: ensemble.mode)
    }

    public func synthesize(members: [KeepOSEnsembleMemberResult], mode: KeepOSEnsembleMode) -> String {
        guard !members.isEmpty else { return "" }
        switch mode {
        case .parallel:
            return members.map { "## \($0.modelID)\n\($0.output)" }.joined(separator: "\n\n")
        case .vote:
            let counts = Dictionary(grouping: members, by: { normalized($0.output) }).mapValues(\.count)
            if let winner = counts.max(by: { $0.value < $1.value }) {
                return members.first { normalized($0.output) == winner.key }?.output ?? members[0].output
            }
            return members[0].output
        case .judge, .critique, .synthesis:
            return members.map { "[\($0.modelID)]\n\($0.output)" }.joined(separator: "\n\n---\n\n")
        }
    }

    private func normalized(_ text: String) -> String {
        text.lowercased().split { $0.isWhitespace || $0.isNewline }.joined(separator: " ")
    }
}
