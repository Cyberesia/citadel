import SwiftUI

struct KeepOSCommandBar: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @EnvironmentObject var router: CitadelShellRouter
    @Binding var isPresented: Bool
    @State private var query = ""
    @FocusState private var focused: Bool

    private let paneWidth: CGFloat = 820
    private let leftRailWidth: CGFloat = 288

    private var needle: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var isSearching: Bool { !needle.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            Divider().opacity(0.3)
            if isSearching {
                searchResultsBody
            } else {
                browseBody
            }
        }
        .frame(width: paneWidth)
        .prismGlass(cornerRadius: 18, padding: 0)
        .shadow(color: .black.opacity(0.35), radius: 28, y: 12)
        .onAppear { focused = true }
    }

    // MARK: - Browse layout

    private var browseBody: some View {
        HStack(alignment: .top, spacing: 0) {
            leftRail
            Divider().opacity(0.3)
            rightWorkspace
        }
        .frame(minHeight: 360, maxHeight: 460)
    }

    private var leftRail: some View {
        VStack(alignment: .leading, spacing: 18) {
            navigatePanel
            actionsPanel
            Spacer(minLength: 0)
        }
        .frame(width: leftRailWidth, alignment: .topLeading)
        .padding(16)
    }

    private var rightWorkspace: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                spacing: 12
            ) {
                entityPanel(title: L10n.keepOSProjects, icon: "folder.fill", items: projectItems)
                entityPanel(title: L10n.keepOSGoals, icon: "target", items: goalItems)
                entityPanel(title: L10n.keepOSTasks, icon: "checklist", items: taskItems)
                entityPanel(title: L10n.keepOSMemory, icon: "brain.head.profile", items: memoryItems)
                entityPanel(title: L10n.keepOSAgents, icon: "cpu", items: agentItems)
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var navigatePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader(L10n.keepOSCommandNavigate)
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)],
                spacing: 6
            ) {
                ForEach(navigateItems) { item in
                    navTile(item)
                }
            }
        }
    }

    private var actionsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader(L10n.keepOSCommandActions)
            VStack(spacing: 6) {
                ForEach(actionItems) { item in
                    actionTile(item)
                }
            }
        }
    }

    // MARK: - Search layout

    private var searchResultsBody: some View {
        ScrollView {
            let results = allSearchResults
            if results.isEmpty {
                Text(L10n.t("No matches", "Aucun résultat"))
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(results) { item in
                        commandRow(item, style: .card)
                    }
                }
                .padding(16)
            }
        }
        .frame(minHeight: 280, maxHeight: 460)
    }

    private var allSearchResults: [CommandResult] {
        (navigateItems + actionItems + projectItems + goalItems + taskItems + memoryItems + agentItems)
    }

    // MARK: - Components

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(PrismTheme.textTertiary)
            TextField(L10n.keepOSCommandPlaceholder, text: $query)
                .textFieldStyle(.plain)
                .font(.ps(15))
                .focused($focused)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(PrismTheme.textTertiary)
                }
                .buttonStyle(PrismHandButtonStyle())
            }
            Text(L10n.t("esc", "échap"))
                .font(.ps(10, weight: .medium, design: .monospaced))
                .foregroundStyle(PrismTheme.textTertiary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(PrismTheme.surfaceMuted.opacity(0.5))
                }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.ps(10, weight: .bold))
            .foregroundStyle(PrismTheme.textTertiary)
            .padding(.horizontal, 2)
    }

    private func navTile(_ item: CommandResult) -> some View {
        Button {
            item.action()
            isPresented = false
        } label: {
            HStack(spacing: 8) {
                Image(systemName: item.icon)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.accentSecondary)
                    .frame(width: 16)
                Text(item.title)
                    .font(.ps(11, weight: .medium))
                    .foregroundStyle(PrismTheme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { panelBackground }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(PrismHandButtonStyle())
    }

    private func actionTile(_ item: CommandResult) -> some View {
        Button {
            item.action()
            isPresented = false
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.ps(12, weight: .semibold))
                    .foregroundStyle(PrismTheme.accent)
                    .frame(width: 22, height: 22)
                    .background {
                        Circle()
                            .fill(PrismTheme.accent.opacity(0.15))
                    }
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.ps(12, weight: .semibold))
                        .foregroundStyle(PrismTheme.textPrimary)
                        .lineLimit(1)
                    Text(item.subtitle)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .font(.ps(10, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { panelBackground }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(PrismHandButtonStyle())
    }

    private func entityPanel(title: String, icon: String, items: [CommandResult]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.accentSecondary)
                Text(title)
                    .font(.ps(12, weight: .semibold))
                    .foregroundStyle(PrismTheme.textPrimary)
                Spacer(minLength: 0)
                Text("\(items.count)")
                    .font(.ps(10, weight: .medium, design: .rounded))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background {
                        Capsule()
                            .fill(PrismTheme.surfaceMuted.opacity(0.55))
                    }
            }

            if items.isEmpty {
                Text(L10n.t("Nothing here yet", "Rien pour l’instant"))
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 2) {
                    ForEach(items.prefix(5)) { item in
                        commandRow(item, style: .compact)
                    }
                }
                if items.count > 5 {
                    Text(L10n.t("+\(items.count - 5) more", "+\(items.count - 5) de plus"))
                        .font(.ps(10, weight: .medium))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .padding(.top, 2)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
        .background { panelBackground }
    }

    private enum RowStyle { case compact, card }

    private func commandRow(_ result: CommandResult, style: RowStyle) -> some View {
        Button {
            result.action()
            isPresented = false
        } label: {
            HStack(spacing: style == .card ? 10 : 8) {
                Image(systemName: result.icon)
                    .font(.ps(style == .card ? 12 : 11, weight: .semibold))
                    .foregroundStyle(PrismTheme.accentSecondary)
                    .frame(width: style == .card ? 22 : 16)
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.title)
                        .font(.ps(style == .card ? 12 : 11, weight: .medium))
                        .foregroundStyle(PrismTheme.textPrimary)
                        .lineLimit(style == .card ? 2 : 1)
                    Text(result.subtitle)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, style == .card ? 12 : 6)
            .padding(.vertical, style == .card ? 10 : 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if style == .card {
                    panelBackground
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PrismHandButtonStyle())
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(PrismTheme.surfaceMuted.opacity(0.38))
    }

    // MARK: - Data

    private var navigateItems: [CommandResult] {
        let keep = CoworkShellMode.allCases.map { mode in
            CommandResult(
                id: "nav.\(mode.rawValue)",
                title: mode.label,
                subtitle: L10n.keepOSCommandGoTo,
                icon: mode.systemImage,
                action: {
                    router.section = .cowork
                    router.coworkMode = mode
                }
            )
        }
        let forge = ForgeShellMode.allCases.map { mode in
            CommandResult(
                id: "nav.forge.\(mode.rawValue)",
                title: mode.label,
                subtitle: L10n.forge,
                icon: mode.systemImage,
                action: {
                    router.section = .forge
                    router.forgeMode = mode
                }
            )
        }
        return (keep + forge).matching(needle)
    }

    private var actionItems: [CommandResult] {
        [
            CommandResult(
                id: "action.project",
                title: L10n.keepOSCreateProject,
                subtitle: L10n.keepOSProjects,
                icon: "folder.badge.plus",
                action: { router.coworkMode = .projects }
            ),
            CommandResult(
                id: "action.goal",
                title: L10n.keepOSCreateGoal,
                subtitle: L10n.keepOSGoals,
                icon: "plus.circle",
                action: {
                    router.coworkMode = .goals
                    keepOS.presentCreateGoal = true
                }
            ),
            CommandResult(
                id: "action.task",
                title: L10n.keepOSCreateTask,
                subtitle: L10n.keepOSTasks,
                icon: "checklist",
                action: {
                    router.coworkMode = .tasks
                    keepOS.presentCreateTask = true
                }
            ),
            CommandResult(
                id: "action.ask-citadel",
                title: L10n.keepOSAskCitadel,
                subtitle: L10n.keepOSMemory,
                icon: "brain.head.profile",
                action: { router.coworkMode = .memory }
            ),
            CommandResult(
                id: "action.doctor",
                title: L10n.keepOSDoctor,
                subtitle: L10n.keepOSControlRoom,
                icon: "stethoscope",
                action: {
                    keepOS.runDoctor()
                    router.coworkMode = .agents
                }
            ),
            CommandResult(
                id: "action.runs",
                title: L10n.keepOSActiveRuns,
                subtitle: L10n.keepOSCommandGoTo,
                icon: "bolt.horizontal",
                action: { router.coworkMode = .missionControl }
            )
        ].matching(needle)
    }

    private var projectItems: [CommandResult] {
        keepOS.projects.map { project in
            CommandResult(
                id: "project.\(project.id.uuidString)",
                title: project.name,
                subtitle: project.objective.isEmpty ? L10n.keepOSProject : project.objective,
                icon: "folder",
                action: {
                    keepOS.selectedProjectID = project.id
                    router.coworkMode = .projects
                }
            )
        }.matching(needle)
    }

    private var goalItems: [CommandResult] {
        keepOS.goals.map { goal in
            let project = keepOS.projectName(for: goal.projectID) ?? L10n.keepOSNoProject
            return CommandResult(
                id: "goal.\(goal.id.uuidString)",
                title: goal.objective,
                subtitle: "\(project) · \(goal.status.rawValue)",
                icon: "target",
                action: {
                    keepOS.selectedGoalID = goal.id
                    if let pid = goal.projectID { keepOS.selectedProjectID = pid }
                    router.coworkMode = .goals
                }
            )
        }.matching(needle)
    }

    private var taskItems: [CommandResult] {
        keepOS.tasks.map { task in
            let project = keepOS.projectName(for: task.projectID) ?? L10n.keepOSNoProject
            return CommandResult(
                id: "task.\(task.id.uuidString)",
                title: task.title,
                subtitle: "\(project) · \(task.status.rawValue)",
                icon: "checklist",
                action: {
                    if let pid = task.projectID { keepOS.selectedProjectID = pid }
                    router.coworkMode = .tasks
                }
            )
        }.matching(needle)
    }

    private var memoryItems: [CommandResult] {
        keepOS.filteredMemories.prefix(12).map { memory in
            CommandResult(
                id: "memory.\(memory.id.uuidString)",
                title: String(memory.content.prefix(80)),
                subtitle: "\(memory.type.rawValue) · \(L10n.keepOSProvenance)",
                icon: "brain.head.profile",
                action: {
                    keepOS.memoryQuery = query
                    router.coworkMode = .memory
                }
            )
        }.matching(needle)
    }

    private var agentItems: [CommandResult] {
        cowork.managedAgents.map { agent in
            CommandResult(
                id: "agent.\(agent.id)",
                title: agent.displayName,
                subtitle: agent.subtitleLine,
                icon: "cpu",
                action: { router.coworkMode = .agents }
            )
        }.matching(needle)
    }
}

private struct CommandResult: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let action: () -> Void
}

private extension Array where Element == CommandResult {
    func matching(_ needle: String) -> [CommandResult] {
        guard !needle.isEmpty else { return self }
        return filter {
            $0.title.lowercased().contains(needle) || $0.subtitle.lowercased().contains(needle)
        }
    }
}
