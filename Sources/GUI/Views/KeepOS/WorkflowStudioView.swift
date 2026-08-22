import SwiftUI

struct WorkflowStudioView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var describe = ""
    @State private var editPrompt = ""
    @State private var exportText = ""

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
                Button(L10n.keepOSDescribeWorkflow) {
                    let text = describe.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        _ = try? keepOS.generateWorkflow(from: text)
                        describe = ""
                    }
                }
                .prismButton(.secondary)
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

            TextField(L10n.keepOSDescribeWorkflow, text: $describe, axis: .vertical)
                .lineLimit(2...4)
                .padding(.horizontal, 16)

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
                    Button(L10n.keepOSExportWorkflow) {
                        exportText = keepOS.exportSelectedWorkflow(yaml: true) ?? ""
                    }
                    .prismButton(.secondary)
                    Button(L10n.keepOSActivateWorkflow) {
                        try? keepOS.runWorkflow(id: id)
                        router.coworkMode = .tasks
                    }
                    .prismButton(.primary)
                }
                if let review = keepOS.pendingWorkflowReview {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Trigger: \(review.trigger)").font(.ps(11))
                        Text("Output: \(review.output)").font(.ps(11))
                        Text("Permissions: \(review.permissions.joined(separator: ", "))").font(.ps(11))
                        Text(review.dataLeavingDevice ? "Data leaving device" : "Stays on device")
                            .font(.ps(11, weight: .medium))
                    }
                    .padding(10)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(PrismTheme.surfaceMuted.opacity(0.35))
                    }
                }
                HStack {
                    TextField(L10n.t("Edit in natural language…", "Modifier en langage naturel…"), text: $editPrompt)
                    Button(L10n.t("Apply", "Appliquer")) {
                        try? keepOS.applyWorkflowEdit(editPrompt)
                        editPrompt = ""
                    }
                    .prismButton(.secondary)
                    .disabled(editPrompt.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !exportText.isEmpty {
                    Text(exportText)
                        .font(.ps(10, design: .monospaced))
                        .textSelection(.enabled)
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
