import Foundation

public struct KeepOSWorkflowDefinition: Codable, Equatable, Sendable {
    public var trigger: String
    public var steps: [String]
    public var tools: [String]
    public var externalServices: [String]
    public var permissions: [String]
    public var dataLeavingDevice: Bool
    public var output: String

    public init(
        trigger: String,
        steps: [String],
        tools: [String] = [],
        externalServices: [String] = [],
        permissions: [String] = [],
        dataLeavingDevice: Bool = false,
        output: String = ""
    ) {
        self.trigger = trigger
        self.steps = steps
        self.tools = tools
        self.externalServices = externalServices
        self.permissions = permissions
        self.dataLeavingDevice = dataLeavingDevice
        self.output = output
    }
}

/// Turns a goal's task graph into a reusable workflow, or a short description into the fewest steps.
public struct KeepOSWorkflowEngine: Sendable {
    public init() {}

    public func generate(from prompt: String, projectID: UUID? = nil) -> (KeepOSWorkflow, [KeepOSWorkflowStep], KeepOSWorkflowDefinition) {
        let definition = parse(prompt)
        let workflow = KeepOSWorkflow(
            name: definition.trigger,
            projectID: projectID,
            definitionJSON: KeepOSJSON.encode(definition),
            sourcePrompt: prompt
        )
        let steps = definition.steps.enumerated().map { index, title in
            KeepOSWorkflowStep(workflowID: workflow.id, title: title, sortOrder: index)
        }
        return (workflow, steps, definition)
    }

    public func applyEdit(_ prompt: String, to definition: KeepOSWorkflowDefinition) -> KeepOSWorkflowDefinition {
        var updated = definition
        let lower = prompt.lowercased()
        if lower.contains("remove") {
            updated.steps.removeAll { step in
                lower.contains(step.lowercased()) || step.split(separator: " ").contains { lower.contains($0.lowercased()) }
            }
        }
        if lower.contains("slack") && !updated.steps.contains(where: { $0.lowercased().contains("slack") }) {
            updated.steps.append("Notify Slack")
            if !updated.externalServices.contains("Slack") { updated.externalServices.append("Slack") }
            updated.dataLeavingDevice = true
        }
        if lower.contains("parallel") {
            updated.steps = updated.steps.map { $0.contains("parallel") ? $0 : $0 }
        }
        if lower.contains("ask me") || lower.contains("approval") {
            updated.steps.append("Ask before sending")
            updated.permissions.append("human-approval")
        }
        return updated
    }

    public func exportJSON(_ definition: KeepOSWorkflowDefinition) -> String {
        KeepOSJSON.encode(definition)
    }

    public func exportYAML(_ definition: KeepOSWorkflowDefinition) -> String {
        var lines = [
            "trigger: \(definition.trigger)",
            "output: \(definition.output)",
            "dataLeavingDevice: \(definition.dataLeavingDevice)",
            "steps:"
        ]
        for step in definition.steps {
            lines.append("  - \(step)")
        }
        if !definition.tools.isEmpty {
            lines.append("tools:")
            definition.tools.forEach { lines.append("  - \($0)") }
        }
        return lines.joined(separator: "\n")
    }

    public func importDefinition(from text: String) -> (KeepOSWorkflowDefinition, [String]) {
        var unsupported: [String] = []
        if let parsed = KeepOSJSON.decode(KeepOSWorkflowDefinition.self, from: text) {
            return (parsed, unsupported)
        }
        if text.contains("nodes:") || text.contains("\"nodes\"") {
            unsupported.append("External graph nodes are not mapped")
        }
        return (parse(text), unsupported)
    }

    public func parse(_ prompt: String) -> KeepOSWorkflowDefinition {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()
        var trigger = "Manual"
        var steps: [String] = []
        var tools: [String] = []
        var services: [String] = []
        var permissions: [String] = ["workspace-read"]
        var output = "Structured result"
        var leaving = false

        if lower.contains("email") {
            trigger = "Email received"
            tools.append("email")
            permissions.append("mail-read")
        }
        if lower.contains("file") && (lower.contains("folder") || lower.contains("appears") || lower.contains("new file")) {
            trigger = "File added to folder"
            tools.append("filesystem")
            permissions.append("fs-read")
        }
        if lower.contains("extract") {
            steps.append("Extract fields")
        }
        if lower.contains("append") || lower.contains("spreadsheet") || lower.contains("csv") {
            steps.append("Append row")
            tools.append("spreadsheet")
            permissions.append("fs-write")
            output = "Updated spreadsheet"
        }
        if lower.contains("slack") {
            steps.append("Notify Slack")
            services.append("Slack")
            leaving = true
        }
        if steps.isEmpty {
            steps = ["Understand request", "Do the work", "Write the result"]
        }
        if !steps.contains(where: { $0.lowercased() == "done" }) {
            steps.append("Done")
        }
        return KeepOSWorkflowDefinition(
            trigger: trigger,
            steps: steps,
            tools: tools,
            externalServices: services,
            permissions: permissions,
            dataLeavingDevice: leaving,
            output: output
        )
    }

    public func makeWorkflow(from goal: KeepOSGoal, tasks: [KeepOSTask]) -> (KeepOSWorkflow, [KeepOSWorkflowStep]) {
        let workflow = KeepOSWorkflow(
            name: goal.objective,
            projectID: goal.projectID,
            goalID: goal.id
        )
        let steps = tasks
            .sorted { $0.sortOrder < $1.sortOrder }
            .enumerated()
            .map { index, task in
                KeepOSWorkflowStep(
                    workflowID: workflow.id,
                    taskID: task.id,
                    title: task.title,
                    sortOrder: index,
                    status: task.status
                )
            }
        return (workflow, steps)
    }

    public func syncSteps(_ steps: [KeepOSWorkflowStep], tasks: [KeepOSTask]) -> [KeepOSWorkflowStep] {
        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        return steps.map { step in
            var updated = step
            if let taskID = step.taskID, let task = byID[taskID] {
                updated.status = task.status
                updated.title = task.title
            }
            return updated
        }
    }
}
