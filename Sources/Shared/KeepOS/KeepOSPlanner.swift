import Foundation

/// Structured goal decomposition — produces an editable task graph, not a markdown checklist.
public struct KeepOSPlanner: Sendable {
    public init() {}

    public func plan(for goal: KeepOSGoal, project: KeepOSProject?) -> [KeepOSTask] {
        let objective = goal.objective.lowercased()
        var tasks: [KeepOSTask] = []
        var order = 0

        func make(
            title: String,
            requirements: String = "",
            expectedOutput: String = "",
            capabilities: [KeepOSAgentCapability] = [],
            verification: String = "",
            risk: KeepOSRiskLevel = .low,
            dependencies: [UUID] = []
        ) -> KeepOSTask {
            var task = KeepOSTask(
                goalID: goal.id,
                projectID: goal.projectID ?? project?.id,
                title: title,
                requirements: requirements,
                expectedOutput: expectedOutput,
                dependencyIDs: dependencies,
                complexity: max(1, capabilities.count),
                requiredCapabilities: capabilities,
                riskLevel: risk,
                verificationMethod: verification,
                status: dependencies.isEmpty ? .ready : .backlog,
                sortOrder: order,
                executionMode: goal.autonomy == .autonomous ? .autonomous : .interactive
            )
            if goal.autonomy == .autonomous {
                let compiler = KeepOSContractCompiler()
                task.completionContract = compiler.infer(from: task)
            }
            order += 1
            return task
        }

        if looksLikeCoding(objective) {
            let research = make(
                title: "Clarify requirements",
                requirements: goal.context.isEmpty ? goal.objective : goal.context,
                expectedOutput: "Requirements summary",
                capabilities: [.research, .chat],
                verification: "Answers key questions from objective"
            )
            tasks.append(research)

            let design = make(
                title: "Design approach",
                requirements: "Propose architecture and file changes",
                expectedOutput: "Implementation plan",
                capabilities: [.code, .chat],
                dependencies: [research.id]
            )
            tasks.append(design)

            let implement = make(
                title: "Implement changes",
                requirements: goal.objective,
                expectedOutput: "Working code in project workspace",
                capabilities: [.code, .files, .shell],
                verification: "build + tests",
                risk: .medium,
                dependencies: [design.id]
            )
            tasks.append(implement)

            let review = make(
                title: "Review implementation",
                requirements: "Check correctness, concurrency, and regressions",
                expectedOutput: "Review notes and fixes if needed",
                capabilities: [.code, .chat],
                verification: "second-agent review",
                dependencies: [implement.id]
            )
            tasks.append(review)

            let verify = make(
                title: "Verify and finalize",
                requirements: goal.desiredOutputs.isEmpty ? "Confirm build and tests pass" : goal.desiredOutputs,
                expectedOutput: "Verified artifact",
                capabilities: [.code, .shell],
                verification: "build + tests + lint",
                dependencies: [review.id]
            )
            tasks.append(verify)
        } else if looksLikeResearch(objective) {
            let gather = make(
                title: "Gather sources",
                requirements: goal.objective,
                expectedOutput: "Curated source list with citations",
                capabilities: [.research, .web],
                verification: "source diversity + recency"
            )
            tasks.append(gather)

            let analyze = make(
                title: "Analyze findings",
                requirements: goal.context,
                expectedOutput: "Structured analysis",
                capabilities: [.research, .chat],
                dependencies: [gather.id]
            )
            tasks.append(analyze)

            let report = make(
                title: "Produce report",
                requirements: goal.desiredOutputs.isEmpty ? "Executive summary with citations" : goal.desiredOutputs,
                expectedOutput: "Final report artifact",
                capabilities: [.chat],
                verification: "required sections present",
                dependencies: [analyze.id]
            )
            tasks.append(report)
        } else {
            let understand = make(
                title: "Understand objective",
                requirements: goal.objective,
                expectedOutput: "Clear success criteria",
                capabilities: [.chat]
            )
            tasks.append(understand)

            let execute = make(
                title: "Execute work",
                requirements: goal.constraints.isEmpty ? goal.objective : "\(goal.objective)\n\nConstraints:\n\(goal.constraints)",
                expectedOutput: goal.desiredOutputs.isEmpty ? "Completed outcome" : goal.desiredOutputs,
                capabilities: [.chat, .files],
                dependencies: [understand.id]
            )
            tasks.append(execute)

            let verify = make(
                title: "Verify outcome",
                requirements: "Confirm the goal objective is met",
                expectedOutput: "Verification result",
                capabilities: [.chat],
                verification: "manual review",
                dependencies: [execute.id]
            )
            tasks.append(verify)
        }

        return tasks
    }

    private func looksLikeCoding(_ text: String) -> Bool {
        let keywords = ["implement", "build", "code", "swift", "fix", "refactor", "api", "feature", "bug", "test"]
        return keywords.contains { text.contains($0) }
    }

    private func looksLikeResearch(_ text: String) -> Bool {
        let keywords = ["research", "analyze", "compare", "investigate", "report", "study", "survey"]
        return keywords.contains { text.contains($0) }
    }
}
