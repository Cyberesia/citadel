import Foundation
import Combine

/// Normalizes system events into a single inspectable stream for Mission Control and diagnostics.
public final class KeepOSEventBus: @unchecked Sendable {
    public static let shared = KeepOSEventBus()

    private let subject = PassthroughSubject<KeepOSEvent, Never>()
    private var store: KeepOSStore?

    public var publisher: AnyPublisher<KeepOSEvent, Never> {
        subject.eraseToAnyPublisher()
    }

    private init() {}

    public func attach(store: KeepOSStore) {
        self.store = store
    }

    @discardableResult
    public func emit(
        category: KeepOSEventCategory,
        name: String,
        detail: String = "",
        projectID: UUID? = nil,
        goalID: UUID? = nil,
        taskID: UUID? = nil,
        runID: UUID? = nil,
        agentID: String? = nil,
        conversationID: String? = nil,
        metadata: [String: String] = [:]
    ) -> KeepOSEvent {
        let metadataJSON: String
        if metadata.isEmpty {
            metadataJSON = "{}"
        } else if let data = try? JSONSerialization.data(withJSONObject: metadata),
                  let string = String(data: data, encoding: .utf8) {
            metadataJSON = string
        } else {
            metadataJSON = "{}"
        }

        let event = KeepOSEvent(
            category: category,
            name: name,
            detail: detail,
            projectID: projectID,
            goalID: goalID,
            taskID: taskID,
            runID: runID,
            agentID: agentID,
            conversationID: conversationID,
            metadataJSON: metadataJSON
        )

        if let store {
            try? store.appendEvent(event)
        }
        subject.send(event)
        return event
    }

    // MARK: - CoworkCore normalization

    func fromCoworkWSEventName(_ eventName: String, body: CoworkWSResponseMessage?) {
        let conversationID = body?.conversationID
        let data = body?.data?.objectValue

        switch eventName {
        case "message.stream", "team.runUpdated", "conversation.listChanged":
            break
        case "confirmation.add":
            emit(
                category: .approval,
                name: "approval.requested",
                detail: data?["title"]?.stringValue ?? "Tool approval required",
                conversationID: conversationID,
                metadata: ["event": eventName]
            )
        case "confirmation.remove", "confirmation.update":
            emit(
                category: .approval,
                name: "approval.updated",
                detail: eventName,
                conversationID: conversationID
            )
        case "turn.completed":
            emit(
                category: .agent,
                name: "agent.turn.completed",
                conversationID: conversationID
            )
        case "cron.job-run":
            emit(
                category: .workflow,
                name: "schedule.job.ran",
                detail: data?["jobId"]?.stringValue ?? data?["job_id"]?.stringValue ?? ""
            )
        case "team.runStarted":
            emit(category: .agent, name: "team.run.started", detail: data?["teamId"]?.stringValue ?? "")
        case "team.runCompleted":
            emit(category: .agent, name: "team.run.completed", detail: data?["teamId"]?.stringValue ?? "")
        default:
            if eventName.hasPrefix("team.") {
                emit(category: .agent, name: eventName, conversationID: conversationID)
            }
        }
    }

    public func fromTaskTransition(_ task: KeepOSTask, previous: KeepOSTaskStatus?) {
        emit(
            category: .task,
            name: "task.status.\(task.status.rawValue)",
            detail: task.title,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            metadata: previous.map { ["from": $0.rawValue] } ?? [:]
        )
    }

    public func fromGoalTransition(_ goal: KeepOSGoal, previous: KeepOSGoalStatus?) {
        emit(
            category: .goal,
            name: "goal.status.\(goal.status.rawValue)",
            detail: goal.objective,
            projectID: goal.projectID,
            goalID: goal.id,
            metadata: previous.map { ["from": $0.rawValue] } ?? [:]
        )
    }

    public func fromRouting(_ task: KeepOSTask, decision: KeepOSRoutingDecision) {
        emit(
            category: .routing,
            name: "task.routed",
            detail: decision.explanation,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            agentID: decision.agentID,
            metadata: [
                "agent": decision.agentID,
                "score": String(format: "%.2f", decision.score)
            ]
        )
    }
}
