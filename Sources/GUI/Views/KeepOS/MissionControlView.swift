import SwiftUI

struct MissionControlView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var controlRoomAgent: CoworkManagedAgent?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                KeepOSProjectContextBar()
                if keepOS.needsYouCount > 0 {
                    needsYouSection
                }
                HStack(alignment: .top, spacing: 16) {
                    activeWorkSection
                        .frame(maxWidth: .infinity)
                    systemSection
                        .frame(width: 280)
                }
                activeRunsSection
                usageSection
                todaySection
                activitySection
            }
            .padding(24)
        }
        .sheet(item: $controlRoomAgent) { agent in
            KeepOSControlRoomView(agent: agent)
                .environmentObject(keepOS)
                .environmentObject(cowork)
                .frame(minWidth: 520, minHeight: 420)
        }
        .onAppear {
            keepOS.syncAttentionFromCowork()
            Task {
                await cowork.refreshManagedAgents()
                await cowork.refreshCronJobs()
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.keepOSMissionControl)
                    .font(.ps(22, weight: .bold, design: .rounded))
                    .foregroundStyle(PrismTheme.textPrimary)
                Text(greetingLine)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            Spacer()
            Button {
                keepOS.showCommandBar = true
            } label: {
                Label(L10n.keepOSCommandBar, systemImage: "command")
            }
            .prismButton(.secondary)
            .keyboardShortcut("k", modifiers: .command)
        }
    }

    private func runBadge(_ run: KeepOSRun) -> String {
        if run.autonomous.qualityGates.contains(where: { $0.status == .failed }) && run.status.isActive {
            return run.status == .autonomous ? L10n.keepOSContinuing : L10n.keepOSGateFailed
        }
        if run.autonomous.detached { return L10n.keepOSDetached }
        if run.status == .needsUser { return L10n.keepOSNeedsYou }
        return run.status.rawValue
    }

    private var greetingLine: String {
        let running = keepOS.runningTasks.count
        let agents = cowork.managedAgents.filter { $0.enabled != false }.count
        let done = keepOS.tasksCompletedToday.count
        return L10n.t(
            "\(agents) agents · \(running) running · \(done) completed today",
            "\(agents) agents · \(running) en cours · \(done) terminées aujourd'hui"
        )
    }

    private var needsYouSection: some View {
        MissionControlSection(title: L10n.keepOSNeedsYou, icon: "bell.badge.fill", accent: PrismTheme.signalDeny) {
            ForEach(keepOS.attentionItems.filter { !$0.resolved }.prefix(8)) { item in
                AttentionRow(item: item) {
                    if item.confirmationCallID != nil {
                        router.coworkMode = .home
                    }
                }
            }
        }
    }

    private var activeWorkSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            MissionControlSection(title: L10n.keepOSActiveWork, icon: "bolt.fill") {
                if keepOS.openGoals.isEmpty && keepOS.runningTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.keepOSNoGoals)
                            .font(.ps(12))
                            .foregroundStyle(PrismTheme.textTertiary)
                        Button(L10n.keepOSCreateGoal) {
                            router.coworkMode = .goals
                            keepOS.presentCreateGoal = true
                        }
                        .prismButton(.primary)
                    }
                } else {
                    ForEach(keepOS.openGoals.prefix(5)) { goal in
                        Button {
                            keepOS.selectedGoalID = goal.id
                            router.coworkMode = .goals
                        } label: {
                            GoalSummaryRow(goal: goal)
                        }
                        .buttonStyle(PrismHandButtonStyle())
                    }
                    ForEach(keepOS.runningTasks.prefix(5)) { task in
                        TaskSummaryRow(task: task)
                    }
                }
            }

            MissionControlSection(title: L10n.keepOSAgents, icon: "cpu") {
                ForEach(cowork.managedAgents.prefix(6)) { agent in
                    Button {
                        keepOS.runDoctor()
                        controlRoomAgent = agent
                    } label: {
                        AgentStatusRow(agent: agent)
                    }
                    .buttonStyle(PrismHandButtonStyle())
                }
                if cowork.managedAgents.isEmpty {
                    Text(L10n.t("No agents reported", "Aucun agent signalé"))
                        .font(.ps(11))
                        .foregroundStyle(PrismTheme.textTertiary)
                }
            }
        }
    }

    private var systemSection: some View {
        MissionControlSection(title: L10n.keepOSSystem, icon: "gearshape.2.fill") {
            SystemStatusRow(
                label: L10n.keepOSCoreStatus,
                value: coreStatusLabel,
                ok: cowork.coreStatus == .running
            )
            SystemStatusRow(
                label: L10n.keepOSFortressStatus,
                value: state.protectionStatusLabel,
                ok: state.netExtStatus == .active
            )
            SystemStatusRow(
                label: L10n.keepOSScheduledJobs,
                value: "\(cowork.cronJobs.count)",
                ok: true
            )
            SystemStatusRow(
                label: L10n.keepOSRunningNow,
                value: "\(keepOS.runningTasks.count)",
                ok: true
            )
        }
    }

    private var coreStatusLabel: String {
        switch cowork.coreStatus {
        case .running: return L10n.t("Running", "En marche")
        case .starting: return L10n.t("Starting", "Démarrage")
        case .stopped: return L10n.t("Stopped", "Arrêté")
        case .failed: return L10n.t("Failed", "Échec")
        }
    }

    private var activeRunsSection: some View {
        MissionControlSection(title: L10n.keepOSActiveRuns, icon: "bolt.horizontal.fill") {
            let runs = keepOS.activeAutonomousRuns
            if runs.isEmpty {
                Text(L10n.t("No active runs", "Aucune exécution active"))
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(runs.prefix(8)) { run in
                    Button {
                        keepOS.inspectingRunID = run.id
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(run.autonomous.objective.isEmpty ? (keepOS.tasks.first { $0.id == run.taskID }?.title ?? "Run") : run.autonomous.objective)
                                    .font(.ps(12, weight: .semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text(runBadge(run))
                                    .font(.ps(10, weight: .medium))
                                    .foregroundStyle(run.autonomous.qualityGates.contains(where: { $0.status == .failed }) ? PrismTheme.signalDeny : PrismTheme.textTertiary)
                            }
                            if !run.autonomous.qualityGates.isEmpty {
                                KeepOSGateProgressView(gates: run.autonomous.qualityGates)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(PrismHandButtonStyle())
                }
            }
        }
    }

    private var usageSection: some View {
        MissionControlSection(title: L10n.keepOSUsage, icon: "chart.bar") {
            let live = cowork.conversationUsage
            let persisted = keepOS.reportedUsageToday
            let input = persisted.inputTokens ?? (live.totalInputTokens > 0 ? live.totalInputTokens : nil)
            let output = persisted.outputTokens ?? (live.totalOutputTokens > 0 ? live.totalOutputTokens : nil)
            if input == nil && output == nil && persisted.cost == nil {
                Text(L10n.keepOSNotReported)
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                HStack(spacing: 20) {
                    StatChip(label: "Input", value: input.map(String.init) ?? L10n.keepOSNotReported)
                    StatChip(label: "Output", value: output.map(String.init) ?? L10n.keepOSNotReported)
                    StatChip(label: L10n.t("Cost", "Coût"), value: persisted.cost.map { String(format: "%.4f", $0) } ?? L10n.keepOSNotReported)
                }
            }
        }
    }

    private var todaySection: some View {
        MissionControlSection(title: L10n.keepOSToday, icon: "sun.max.fill") {
            HStack(spacing: 24) {
                StatChip(label: L10n.keepOSCompletedToday, value: "\(keepOS.tasksCompletedToday.count)")
                StatChip(label: L10n.keepOSGoals, value: "\(keepOS.openGoals.count)")
                StatChip(label: L10n.keepOSTasks, value: "\(keepOS.readyTasks.count) ready")
                StatChip(label: L10n.keepOSMemory, value: "\(keepOS.memories.count)")
            }
        }
    }

    private var activitySection: some View {
        MissionControlSection(title: L10n.keepOSActivity, icon: "waveform.path.ecg") {
            ForEach(keepOS.events.prefix(20)) { event in
                EventRow(event: event)
            }
            if keepOS.events.isEmpty {
                Text(L10n.t("No recent activity", "Aucune activité récente"))
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
        }
    }
}

// MARK: - Components

private struct MissionControlSection<Content: View>: View {
    let title: String
    let icon: String
    var accent: Color = PrismTheme.accent
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.ps(13, weight: .semibold))
                .foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(PrismTheme.surfaceMuted.opacity(0.35))
            }
        }
    }
}

private struct AttentionRow: View {
    let item: KeepOSAttentionItem
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.ps(12, weight: .semibold))
                    .foregroundStyle(PrismTheme.textPrimary)
                if !item.detail.isEmpty {
                    Text(item.detail)
                        .font(.ps(11))
                        .foregroundStyle(PrismTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(PrismHandButtonStyle())
    }
}

private struct GoalSummaryRow: View {
    let goal: KeepOSGoal

    var body: some View {
        HStack {
            Image(systemName: "target")
                .foregroundStyle(PrismTheme.accentSecondary)
            Text(goal.objective)
                .font(.ps(12))
                .foregroundStyle(PrismTheme.textPrimary)
                .lineLimit(1)
            Spacer()
            Text(goal.status.rawValue)
                .font(.ps(10, weight: .medium))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }
}

private struct TaskSummaryRow: View {
    let task: KeepOSTask

    var body: some View {
        HStack {
            Image(systemName: "checklist")
                .foregroundStyle(PrismTheme.accent)
            Text(task.title)
                .font(.ps(12))
                .foregroundStyle(PrismTheme.textPrimary)
                .lineLimit(1)
            Spacer()
            if let agent = task.assignedAgentID {
                Text(agent)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
        }
    }
}

private struct AgentStatusRow: View {
    let agent: CoworkManagedAgent

    var body: some View {
        HStack {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(agent.displayName)
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textPrimary)
                Text(agent.subtitleLine)
                    .font(.ps(9))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .lineLimit(1)
            }
            Spacer()
            Text(agent.status ?? agent.health ?? "—")
                .font(.ps(10))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }

    private var statusColor: Color {
        if agent.status == "available" || agent.health == "healthy" { return .green }
        if agent.status == "offline" { return .gray }
        return PrismTheme.accent
    }
}

private struct SystemStatusRow: View {
    let label: String
    let value: String
    let ok: Bool

    var body: some View {
        HStack {
            Text(label)
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.ps(11, weight: .medium))
                .foregroundStyle(ok ? PrismTheme.textPrimary : PrismTheme.signalDeny)
        }
    }
}

private struct StatChip: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.ps(16, weight: .bold, design: .rounded))
                .foregroundStyle(PrismTheme.textPrimary)
            Text(label)
                .font(.ps(10))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }
}

private struct EventRow: View {
    let event: KeepOSEvent

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(event.timestamp, style: .time)
                .font(.ps(10, design: .monospaced))
                .foregroundStyle(PrismTheme.textTertiary)
                .frame(width: 52, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.name)
                    .font(.ps(11, weight: .medium))
                    .foregroundStyle(PrismTheme.textPrimary)
                if !event.detail.isEmpty {
                    Text(event.detail)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }
}
