import SwiftUI

struct GoalsView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var showCreate = false
    @State private var objective = ""
    @State private var context = ""
    @State private var autonomy: KeepOSAutonomyLevel = .supervised
    @State private var doneWhen = ""
    @State private var draftProjectID: UUID?

    var body: some View {
        HStack(spacing: 0) {
            goalList
                .frame(width: 300)
            Divider().opacity(0.3)
            goalDetail
                .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showCreate) { createSheet }
        .onChange(of: keepOS.presentCreateGoal) { _, present in
            if present {
                draftProjectID = keepOS.selectedProjectID
                showCreate = true
                keepOS.presentCreateGoal = false
            }
        }
    }

    private var goalList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.keepOSGoals)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Button(L10n.keepOSCreateGoal) {
                    draftProjectID = keepOS.selectedProjectID
                    showCreate = true
                }
                .prismButton(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            KeepOSProjectContextBar()
                .padding(.horizontal, 16)

            List(selection: Binding(
                get: { keepOS.selectedGoalID },
                set: { keepOS.selectedGoalID = $0 }
            )) {
                ForEach(keepOS.scopedGoals) { goal in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.objective)
                            .font(.ps(12, weight: .medium))
                            .lineLimit(2)
                        Text(goalMeta(goal))
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    .tag(Optional(goal.id))
                }
            }
            .listStyle(.plain)
        }
    }

    @ViewBuilder
    private var goalDetail: some View {
        if let id = keepOS.selectedGoalID,
           let goal = keepOS.goals.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(goal.objective)
                        .font(.ps(18, weight: .bold))

                    HStack(spacing: 12) {
                        statusBadge(goal.status.rawValue)
                        statusBadge(goal.autonomy.rawValue)
                        statusBadge(goal.priority.rawValue)
                        statusBadge(keepOS.projectName(for: goal.projectID) ?? L10n.keepOSNoProject)
                    }

                    if !goal.context.isEmpty {
                        section("Context", goal.context)
                    }
                    if !goal.desiredOutputs.isEmpty {
                        section(L10n.keepOSDoneWhen, goal.desiredOutputs)
                    }

                    let goalTasks = keepOS.tasks.filter { $0.goalID == goal.id }.sorted { $0.sortOrder < $1.sortOrder }
                    if !goalTasks.isEmpty {
                        Text(L10n.t("Task plan", "Plan de tâches"))
                            .font(.ps(13, weight: .semibold))
                        ForEach(goalTasks) { task in
                            HStack {
                                Text(task.title)
                                    .font(.ps(12))
                                Spacer()
                                Text(task.status.rawValue)
                                    .font(.ps(10))
                                    .foregroundStyle(PrismTheme.textTertiary)
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    nextStepBanner(goal: goal, hasTasks: !goalTasks.isEmpty)

                    HStack(spacing: 10) {
                        if goalTasks.isEmpty {
                            Button(L10n.keepOSPlanGoal) { planGoal(goal.id) }
                                .prismButton(.primary)
                        } else if goal.status != .active && goal.status != .completed {
                            Button(L10n.keepOSLaunchGoal) { launchGoal(goal.id) }
                                .prismButton(.primary)
                            Button(L10n.keepOSPlanGoal) { planGoal(goal.id) }
                                .prismButton(.secondary)
                            Button(L10n.keepOSOpenTasks) { router.coworkMode = .tasks }
                                .prismButton(.secondary)
                        } else {
                            Button(L10n.keepOSOpenTasks) { router.coworkMode = .tasks }
                                .prismButton(.primary)
                            Button(L10n.keepOSPlanGoal) { planGoal(goal.id) }
                                .prismButton(.secondary)
                            Button(L10n.keepOSFromGoal) {
                                _ = try? keepOS.createWorkflowFromGoal(id: goal.id)
                                router.coworkMode = .workflows
                            }
                            .prismButton(.secondary)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(L10n.keepOSNoGoals)
                .font(.ps(13))
                .foregroundStyle(PrismTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var createSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.keepOSCreateGoal)
                .font(.ps(16, weight: .bold))
            KeepOSProjectPicker(projectID: $draftProjectID)
            TextField(L10n.t("Objective", "Objectif"), text: $objective, axis: .vertical)
                .lineLimit(3...6)
            TextField(L10n.t("Context", "Contexte"), text: $context, axis: .vertical)
                .lineLimit(2...4)
            Picker(L10n.t("Autonomy", "Autonomie"), selection: $autonomy) {
                ForEach(KeepOSAutonomyLevel.allCases, id: \.self) { level in
                    Text(level.rawValue).tag(level)
                }
            }
            TextField(L10n.keepOSDoneWhen, text: $doneWhen, axis: .vertical)
                .lineLimit(2...4)
            HStack {
                Spacer()
                Button(L10n.t("Cancel", "Annuler")) { showCreate = false }
                    .prismButton(.secondary)
                Button(L10n.t("Create", "Créer")) { createGoal() }
                    .prismButton(.primary)
            }
        }
        .padding(24)
        .frame(width: 440)
        .onAppear { draftProjectID = keepOS.selectedProjectID }
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.ps(12, weight: .semibold))
                .foregroundStyle(PrismTheme.textSecondary)
            Text(body)
                .font(.ps(12))
        }
    }

    private func statusBadge(_ text: String) -> some View {
        Text(text)
            .font(.ps(10, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(PrismTheme.surfaceMuted.opacity(0.5)))
    }

    private func nextStepBanner(goal: KeepOSGoal, hasTasks: Bool) -> some View {
        let text: String
        if !hasTasks {
            text = L10n.keepOSNextGeneratePlan
        } else if goal.status != .active && goal.status != .completed {
            text = L10n.keepOSNextStartGoal
        } else {
            text = L10n.keepOSNextRunTasks
        }
        return Text(text)
            .font(.ps(12))
            .foregroundStyle(PrismTheme.textSecondary)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(PrismTheme.accent.opacity(0.12))
            }
    }

    private func createGoal() {
        guard !objective.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        do {
            let goal = try keepOS.createGoal(
                objective: objective.trimmingCharacters(in: .whitespaces),
                projectID: draftProjectID,
                context: context,
                autonomy: autonomy,
                desiredOutputs: doneWhen
            )
            keepOS.selectedProjectID = draftProjectID
            keepOS.selectedGoalID = goal.id
            objective = ""
            context = ""
            doneWhen = ""
            showCreate = false
        } catch {
            keepOS.lastError = error.localizedDescription
        }
    }

    private func planGoal(_ id: UUID) {
        do {
            _ = try keepOS.planGoal(id: id)
        } catch {
            keepOS.lastError = error.localizedDescription
        }
    }

    private func launchGoal(_ id: UUID) {
        do { try keepOS.activateGoal(id: id) }
        catch { keepOS.lastError = error.localizedDescription }
    }

    private func goalMeta(_ goal: KeepOSGoal) -> String {
        let project = keepOS.projectName(for: goal.projectID) ?? L10n.keepOSNoProject
        return "\(project) · \(goal.status.rawValue)"
    }
}
