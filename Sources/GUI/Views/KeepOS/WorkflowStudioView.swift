import SwiftUI

struct WorkflowStudioView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter

    var body: some View {
        HStack(spacing: 0) {
            workflowList
                .frame(width: 300)
            Divider().opacity(0.3)
            canvas
                .frame(maxWidth: .infinity)
        }
        .onAppear {
            if let id = keepOS.selectedWorkflowID {
                keepOS.refreshWorkflowSteps(id: id)
            }
        }
    }

    private var workflowList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.keepOSWorkflows)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Button(L10n.keepOSFromGoal) {
                    if let goalID = keepOS.selectedGoalID ?? keepOS.scopedGoals.first?.id {
                        try? keepOS.createWorkflowFromGoal(id: goalID)
                    } else {
                        router.coworkMode = .goals
                    }
                }
                .prismButton(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            if keepOS.workflows.isEmpty {
                Text(L10n.keepOSNoWorkflows)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(.horizontal, 16)
                Spacer()
            } else {
                List(selection: Binding(
                    get: { keepOS.selectedWorkflowID },
                    set: { keepOS.selectedWorkflowID = $0 }
                )) {
                    ForEach(keepOS.workflows) { workflow in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workflow.name)
                                .font(.ps(12, weight: .medium))
                                .lineLimit(2)
                            Text(keepOS.projectName(for: workflow.projectID) ?? L10n.keepOSNoProject)
                                .font(.ps(10))
                                .foregroundStyle(PrismTheme.textTertiary)
                        }
                        .tag(Optional(workflow.id))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var canvas: some View {
        if let id = keepOS.selectedWorkflowID,
           let workflow = keepOS.workflows.first(where: { $0.id == id }) {
            let steps = keepOS.workflowSteps[id] ?? []
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(workflow.name)
                        .font(.ps(18, weight: .bold))
                    Spacer()
                    Button(L10n.keepOSRunWorkflow) {
                        try? keepOS.runWorkflow(id: id)
                        router.coworkMode = .tasks
                    }
                    .prismButton(.primary)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(spacing: 0) {
                                    Circle()
                                        .fill(stepColor(step.status))
                                        .frame(width: 10, height: 10)
                                        .padding(.top, 6)
                                    if index < steps.count - 1 {
                                        Rectangle()
                                            .fill(PrismTheme.textTertiary.opacity(0.25))
                                            .frame(width: 1, height: 36)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(step.title)
                                        .font(.ps(13, weight: .semibold))
                                    Text(step.status.rawValue)
                                        .font(.ps(10))
                                        .foregroundStyle(PrismTheme.textTertiary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                Spacer()
            }
            .padding(24)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 28))
                    .foregroundStyle(PrismTheme.accentSecondary)
                Text(L10n.keepOSNoWorkflows)
                    .font(.ps(14, weight: .semibold))
                Text(L10n.keepOSFromGoal)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func stepColor(_ status: KeepOSTaskStatus) -> Color {
        switch status {
        case .done: return .green
        case .running, .review: return PrismTheme.accent
        case .failed: return PrismTheme.signalDeny
        default: return PrismTheme.textTertiary
        }
    }
}
