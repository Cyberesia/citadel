import Foundation

public enum KeepOSGateKind: String, Codable, CaseIterable, Sendable {
    case count
    case fileExists
    case commandExit
    case testSuite
    case schema
    case regex
    case contentRequirements
    case artifact
    case sourceCount
    case customScript
    case secondAgentReview
    case llmJudge
    case humanApproval
}

public enum KeepOSGateStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case passed
    case failed
    case unavailable
    case notConfigured
}

public struct KeepOSContractItem: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var kind: KeepOSGateKind
    public var requirement: String
    public var requiredCount: Int?

    public init(
        id: UUID = UUID(),
        title: String,
        kind: KeepOSGateKind = .contentRequirements,
        requirement: String = "",
        requiredCount: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.requirement = requirement
        self.requiredCount = requiredCount
    }
}

public struct KeepOSQualityGate: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var kind: KeepOSGateKind
    public var title: String
    public var requirement: String
    public var requiredCount: Int?
    public var currentCount: Int?
    public var status: KeepOSGateStatus
    public var evidence: String
    public var command: String?

    public init(
        id: UUID = UUID(),
        kind: KeepOSGateKind,
        title: String,
        requirement: String = "",
        requiredCount: Int? = nil,
        currentCount: Int? = nil,
        status: KeepOSGateStatus = .pending,
        evidence: String = "",
        command: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.requirement = requirement
        self.requiredCount = requiredCount
        self.currentCount = currentCount
        self.status = status
        self.evidence = evidence
        self.command = command
    }
}

public struct KeepOSTokenUsage: Codable, Equatable, Sendable {
    public var inputTokens: Int?
    public var outputTokens: Int?
    public var cachedTokens: Int?
    public var cost: Double?
    public var currency: String

    public init(
        inputTokens: Int? = nil,
        outputTokens: Int? = nil,
        cachedTokens: Int? = nil,
        cost: Double? = nil,
        currency: String = "USD"
    ) {
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cachedTokens = cachedTokens
        self.cost = cost
        self.currency = currency
    }

    public var isReported: Bool {
        inputTokens != nil || outputTokens != nil || cost != nil
    }

    public mutating func mergeReported(_ other: KeepOSTokenUsage) {
        if let input = other.inputTokens {
            inputTokens = (inputTokens ?? 0) + input
        }
        if let output = other.outputTokens {
            outputTokens = (outputTokens ?? 0) + output
        }
        if let cached = other.cachedTokens {
            cachedTokens = (cachedTokens ?? 0) + cached
        }
        if let cost = other.cost {
            self.cost = (self.cost ?? 0) + cost
        }
    }
}

public struct KeepOSAutonomousPayload: Codable, Equatable, Sendable {
    public var detached: Bool
    public var paused: Bool
    public var iterations: Int
    public var maxIterations: Int
    public var currentStep: String
    public var workspacePath: String
    public var lastOutput: String
    public var lastActivity: Date
    public var tokenUsage: KeepOSTokenUsage
    public var qualityGates: [KeepOSQualityGate]
    public var completionContract: [KeepOSContractItem]
    public var executionMode: KeepOSExecutionMode
    public var profileID: UUID?
    public var harnessID: String?
    public var routingExplanation: String
    public var steerInstruction: String
    public var objective: String

    public init(
        detached: Bool = false,
        paused: Bool = false,
        iterations: Int = 0,
        maxIterations: Int = 8,
        currentStep: String = "",
        workspacePath: String = "",
        lastOutput: String = "",
        lastActivity: Date = Date(),
        tokenUsage: KeepOSTokenUsage = KeepOSTokenUsage(),
        qualityGates: [KeepOSQualityGate] = [],
        completionContract: [KeepOSContractItem] = [],
        executionMode: KeepOSExecutionMode = .interactive,
        profileID: UUID? = nil,
        harnessID: String? = nil,
        routingExplanation: String = "",
        steerInstruction: String = "",
        objective: String = ""
    ) {
        self.detached = detached
        self.paused = paused
        self.iterations = iterations
        self.maxIterations = maxIterations
        self.currentStep = currentStep
        self.workspacePath = workspacePath
        self.lastOutput = lastOutput
        self.lastActivity = lastActivity
        self.tokenUsage = tokenUsage
        self.qualityGates = qualityGates
        self.completionContract = completionContract
        self.executionMode = executionMode
        self.profileID = profileID
        self.harnessID = harnessID
        self.routingExplanation = routingExplanation
        self.steerInstruction = steerInstruction
        self.objective = objective
    }

    public var failedGates: [KeepOSQualityGate] {
        qualityGates.filter { $0.status == .failed }
    }

    public var allDeterministicGatesPassed: Bool {
        let evaluable = qualityGates.filter { $0.status != .notConfigured && $0.status != .unavailable }
        return !evaluable.isEmpty && evaluable.allSatisfy { $0.status == .passed }
    }
}

public struct KeepOSGateContext: Sendable {
    public var assistantText: String
    public var workspaceURL: URL?
    public var artifactPaths: [String]
    public var allowProcess: Bool

    public init(
        assistantText: String,
        workspaceURL: URL? = nil,
        artifactPaths: [String] = [],
        allowProcess: Bool = false
    ) {
        self.assistantText = assistantText
        self.workspaceURL = workspaceURL
        self.artifactPaths = artifactPaths
        self.allowProcess = allowProcess
    }
}

public enum KeepOSAutonomousDecision: Equatable, Sendable {
    case complete(summary: String)
    case continueWith(prompt: String)
    case needsUser(reason: String)
    case failed(reason: String)
}

/// Deterministic quality gates. Never invents a pass.
public struct KeepOSQualityGateEngine: Sendable {
    public init() {}

    public func evaluate(_ gates: [KeepOSQualityGate], context: KeepOSGateContext) -> [KeepOSQualityGate] {
        gates.map { evaluate($0, context: context) }
    }

    public func evaluate(_ gate: KeepOSQualityGate, context: KeepOSGateContext) -> KeepOSQualityGate {
        var updated = gate
        switch gate.kind {
        case .count:
            let count = Self.countListItems(context.assistantText)
            updated.currentCount = count
            let needed = gate.requiredCount ?? Self.parseRequiredCount(gate.requirement) ?? 1
            updated.requiredCount = needed
            if count >= needed {
                updated.status = .passed
                updated.evidence = "\(count) / \(needed)"
            } else {
                updated.status = .failed
                updated.evidence = "Required \(needed). Current: \(count)."
            }
        case .fileExists:
            let name = gate.requirement.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, let root = context.workspaceURL else {
                updated.status = .notConfigured
                updated.evidence = "No workspace or file name."
                return updated
            }
            let url = name.hasPrefix("/") ? URL(fileURLWithPath: name) : root.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                updated.status = .passed
                updated.evidence = url.path
            } else {
                updated.status = .failed
                updated.evidence = "Missing file: \(name)"
            }
        case .regex:
            guard !gate.requirement.isEmpty else {
                updated.status = .notConfigured
                updated.evidence = "No pattern."
                return updated
            }
            if context.assistantText.range(of: gate.requirement, options: .regularExpression) != nil {
                updated.status = .passed
                updated.evidence = "Pattern matched."
            } else {
                updated.status = .failed
                updated.evidence = "Pattern not found."
            }
        case .contentRequirements:
            let phrases = gate.requirement
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
            guard !phrases.isEmpty else {
                updated.status = .notConfigured
                updated.evidence = "No required phrases."
                return updated
            }
            let hay = context.assistantText.lowercased()
            let missing = phrases.filter { !hay.contains($0) }
            if missing.isEmpty {
                updated.status = .passed
                updated.evidence = "All required phrases present."
            } else {
                updated.status = .failed
                updated.evidence = "Missing: \(missing.joined(separator: ", "))"
            }
        case .schema:
            let text = context.assistantText.trimmingCharacters(in: .whitespacesAndNewlines)
            let jsonSlice = Self.extractJSON(from: text) ?? text
            guard let data = jsonSlice.data(using: .utf8),
                  (try? JSONSerialization.jsonObject(with: data)) != nil else {
                updated.status = .failed
                updated.evidence = "Output is not valid JSON."
                return updated
            }
            let keys = gate.requirement
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if keys.isEmpty {
                updated.status = .passed
                updated.evidence = "JSON parsed."
            } else if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let missing = keys.filter { object[$0] == nil }
                if missing.isEmpty {
                    updated.status = .passed
                    updated.evidence = "Required keys present."
                } else {
                    updated.status = .failed
                    updated.evidence = "Missing keys: \(missing.joined(separator: ", "))"
                }
            } else {
                updated.status = .failed
                updated.evidence = "JSON is not an object."
            }
        case .sourceCount:
            let count = Self.countSources(context.assistantText)
            updated.currentCount = count
            let needed = gate.requiredCount ?? Self.parseRequiredCount(gate.requirement) ?? 1
            updated.requiredCount = needed
            if count >= needed {
                updated.status = .passed
                updated.evidence = "\(count) / \(needed) sources"
            } else {
                updated.status = .failed
                updated.evidence = "Required \(needed) sources. Current: \(count)."
            }
        case .artifact:
            let name = gate.requirement.trimmingCharacters(in: .whitespacesAndNewlines)
            let hit = context.artifactPaths.contains { path in
                name.isEmpty || path.lowercased().contains(name.lowercased()) || (path as NSString).lastPathComponent == name
            }
            if hit {
                updated.status = .passed
                updated.evidence = "Artifact present."
            } else {
                updated.status = .failed
                updated.evidence = name.isEmpty ? "No artifacts." : "Missing artifact: \(name)"
            }
        case .commandExit, .testSuite, .customScript:
            guard context.allowProcess, let command = gate.command ?? optionalCommand(from: gate.requirement), !command.isEmpty else {
                updated.status = .notConfigured
                updated.evidence = "Command not configured."
                return updated
            }
            let result = Self.runCommand(command, cwd: context.workspaceURL)
            updated.status = result.exitCode == 0 ? .passed : .failed
            updated.evidence = result.exitCode == 0
                ? "Exit 0"
                : "Exit \(result.exitCode): \(result.output.prefix(240))"
        case .humanApproval:
            if gate.status == .passed {
                return gate
            }
            updated.status = .pending
            updated.evidence = "Waiting for approval."
        case .llmJudge, .secondAgentReview:
            updated.status = .notConfigured
            updated.evidence = "Not configured."
        }
        return updated
    }

    public func continuationPrompt(objective: String, gates: [KeepOSQualityGate], steer: String) -> String {
        let failed = gates.filter { $0.status == .failed }
        var lines = [
            "Quality gates failed. Do not stop. Do not ask the user to type continue.",
            "",
            "Objective:",
            objective,
            "",
            "Failed gates:"
        ]
        for gate in failed {
            lines.append("- \(gate.title): \(gate.evidence)")
        }
        lines.append("")
        lines.append("Continue from existing work. Produce only what is still missing. Do not discard completed work.")
        if !steer.isEmpty {
            lines.append("")
            lines.append("Additional steering:")
            lines.append(steer)
        }
        return lines.joined(separator: "\n")
    }

    public static func countListItems(_ text: String) -> Int {
        let lines = text.split(whereSeparator: \.isNewline).map { String($0) }
        var numbered = 0
        var bullets = 0
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.range(of: #"^\d+[\.\)\:]"#, options: .regularExpression) != nil {
                numbered += 1
            } else if trimmed.range(of: #"^[-*•]"#, options: .regularExpression) != nil {
                bullets += 1
            }
        }
        if numbered >= 2 { return numbered }
        if bullets >= 2 { return bullets }
        let ideas = lines.filter {
            $0.range(of: #"idea\s*\d+"#, options: [.regularExpression, .caseInsensitive]) != nil
        }
        if ideas.count >= 2 { return ideas.count }
        return max(numbered, bullets, ideas.count)
    }

    public static func parseRequiredCount(_ text: String) -> Int? {
        let pattern = #"(\d+)\s+(ideas?|topics?|concepts?|items?|sources?|results?)"#
        guard let match = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
            if let first = text.split(whereSeparator: { !$0.isNumber }).first, let value = Int(first) {
                return value
            }
            return nil
        }
        let slice = String(text[match])
        return Int(slice.split(whereSeparator: { !$0.isNumber }).first.map(String.init) ?? "")
    }

    public static func countSources(_ text: String) -> Int {
        let pattern = #"https?://[^\s\)]+"#
        let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let urls = regex?.numberOfMatches(in: text, options: [], range: range) ?? 0
        if urls > 0 { return urls }
        let named = text.split(whereSeparator: \.isNewline).filter {
            $0.lowercased().contains("source") || $0.contains("—") || $0.contains(" - ")
        }
        return named.count
    }

    public static func extractJSON(from text: String) -> String? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") else {
            if let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]") {
                return String(text[start...end])
            }
            return nil
        }
        return String(text[start...end])
    }

    private func optionalCommand(from requirement: String) -> String? {
        let trimmed = requirement.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("swift ") || trimmed.hasPrefix("xcodebuild") || trimmed.hasPrefix("npm ") {
            return trimmed
        }
        return nil
    }

    private static func runCommand(_ command: String, cwd: URL?) -> (exitCode: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        if let cwd { process.currentDirectoryURL = cwd }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return (process.terminationStatus, output)
        } catch {
            return (1, error.localizedDescription)
        }
    }
}

public struct KeepOSContractCompiler: Sendable {
    public init() {}

    public func compile(task: KeepOSTask, extra: [KeepOSContractItem] = []) -> [KeepOSQualityGate] {
        var items = task.completionContract + extra
        if items.isEmpty {
            items = infer(from: task)
        }
        return items.map { item in
            KeepOSQualityGate(
                kind: item.kind,
                title: item.title,
                requirement: item.requirement.isEmpty ? item.title : item.requirement,
                requiredCount: item.requiredCount
            )
        }
    }

    public func infer(from task: KeepOSTask) -> [KeepOSContractItem] {
        let corpus = [task.title, task.expectedOutput, task.verificationMethod, task.requirements]
            .joined(separator: "\n")
        var items: [KeepOSContractItem] = []
        if let count = KeepOSQualityGateEngine.parseRequiredCount(corpus) {
            items.append(KeepOSContractItem(
                title: "Produce \(count) items",
                kind: .count,
                requirement: corpus,
                requiredCount: count
            ))
        }
        let lower = corpus.lowercased()
        if lower.contains("build") && (lower.contains("succeed") || lower.contains("builds") || lower.contains("compile")) {
            items.append(KeepOSContractItem(title: "Application builds", kind: .contentRequirements, requirement: "build,succeed"))
        }
        if lower.contains("test") && (lower.contains("pass") || lower.contains("suite")) {
            items.append(KeepOSContractItem(title: "Tests pass", kind: .contentRequirements, requirement: "test,pass"))
        }
        if items.isEmpty, !task.expectedOutput.isEmpty {
            items.append(KeepOSContractItem(
                title: task.expectedOutput,
                kind: .contentRequirements,
                requirement: task.expectedOutput
            ))
        }
        return items
    }
}

public struct KeepOSAutonomousLoop: Sendable {
    private let engine = KeepOSQualityGateEngine()

    public init() {}

    public func decide(
        run: KeepOSRun,
        task: KeepOSTask,
        output: String,
        hadError: Bool,
        artifactPaths: [String] = []
    ) -> (KeepOSRun, KeepOSAutonomousDecision) {
        var updated = run
        updated.autonomous.lastOutput = output
        updated.autonomous.lastActivity = Date()
        updated.autonomous.iterations += 1

        if hadError {
            updated.status = .failed
            updated.verificationStatus = .failed
            return (updated, .failed(reason: updated.summary.isEmpty ? "The run reported an error." : updated.summary))
        }

        let workspace = updated.autonomous.workspacePath.isEmpty
            ? nil
            : URL(fileURLWithPath: updated.autonomous.workspacePath)
        let context = KeepOSGateContext(
            assistantText: output,
            workspaceURL: workspace,
            artifactPaths: artifactPaths
        )
        updated.status = .verifying
        updated.autonomous.qualityGates = engine.evaluate(updated.autonomous.qualityGates, context: context)
        updated.appendStep("verified", detail: updated.autonomous.qualityGates.map { "\($0.title): \($0.status.rawValue)" }.joined(separator: "; "))

        if updated.autonomous.qualityGates.contains(where: { $0.kind == .humanApproval && $0.status != .passed }) {
            updated.status = .needsUser
            updated.verificationStatus = .pending
            return (updated, .needsUser(reason: "A quality gate requires your approval."))
        }

        let failed = updated.autonomous.failedGates
        if failed.isEmpty {
            let configured = updated.autonomous.qualityGates.filter { $0.status != .notConfigured }
            if configured.isEmpty {
                updated.status = .completed
                updated.verificationStatus = .unavailable
                return (updated, .complete(summary: "No enforceable gates were configured."))
            }
            updated.status = .completed
            updated.verificationStatus = .passed
            updated.endedAt = Date()
            return (updated, .complete(summary: "All quality gates passed."))
        }

        if updated.autonomous.iterations >= updated.autonomous.maxIterations {
            updated.status = .needsUser
            updated.verificationStatus = .failed
            return (updated, .needsUser(reason: "Quality gates still failing after \(updated.autonomous.iterations) iterations."))
        }

        updated.status = .gateFailed
        updated.verificationStatus = .failed
        let prompt = engine.continuationPrompt(
            objective: updated.autonomous.objective.isEmpty ? task.title : updated.autonomous.objective,
            gates: updated.autonomous.qualityGates,
            steer: updated.autonomous.steerInstruction
        )
        updated.autonomous.steerInstruction = ""
        updated.status = .autonomous
        updated.autonomous.currentStep = "Continuing after failed gate"
        updated.appendStep("gate.continue", detail: failed.map(\.evidence).joined(separator: " "))
        return (updated, .continueWith(prompt: prompt))
    }
}
