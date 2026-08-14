import Foundation

/// Turns a goal's task graph into a reusable workflow.
public struct KeepOSWorkflowEngine: Sendable {
    public init() {}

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
