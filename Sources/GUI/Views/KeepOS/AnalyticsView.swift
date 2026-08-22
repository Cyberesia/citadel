import SwiftUI

struct AnalyticsView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(L10n.keepOSAnalytics)
                    .font(.ps(18, weight: .bold))

                performanceSection
                recentRunsSection
            }
            .padding(24)
        }
    }

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.keepOSSuccessRate)
                .font(.ps(13, weight: .semibold))
            if keepOS.agentPerformance.isEmpty {
                Text(L10n.keepOSNoAnalytics)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(Array(keepOS.agentPerformance.enumerated()), id: \.offset) { _, record in
                    HStack {
                        Text(record.agentID)
                            .font(.ps(12, weight: .medium))
                        Text(record.taskType)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                        Spacer()
                        Text("\(Int(record.successRate * 100))%")
                            .font(.ps(12, weight: .semibold, design: .rounded))
                        Text("\(record.successCount)/\(record.successCount + record.failureCount)")
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    .padding(10)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(PrismTheme.surfaceMuted.opacity(0.35))
                    }
                }
            }
        }
    }

    private var recentRunsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.keepOSRunTimeline)
                .font(.ps(13, weight: .semibold))
            ForEach(keepOS.runs.prefix(12)) { run in
                runRow(run)
            }
        }
    }

    private func runRow(_ run: KeepOSRun) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(taskTitle(for: run.taskID) ?? String(run.summary.prefix(40)))
                    .font(.ps(12, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text(run.status.rawValue)
                    .font(.ps(10, weight: .medium))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            if let route = run.privacyRoute {
                Text(route.rawValue)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.accentSecondary)
            }
            if !run.timeline.isEmpty {
                ForEach(run.timeline) { step in
                    HStack(spacing: 8) {
                        Text(step.at, style: .time)
                            .font(.ps(9, design: .monospaced))
                            .foregroundStyle(PrismTheme.textTertiary)
                            .frame(width: 48, alignment: .leading)
                        Text(step.name)
                            .font(.ps(10, weight: .medium))
                        Text(step.detail)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
            HStack(spacing: 8) {
                Button(run.status.isActive ? L10n.keepOSAttach : L10n.t("Open", "Ouvrir")) {
                    keepOS.inspectingRunID = run.id
                    if run.status.isActive {
                        Task { await keepOS.attachRun(id: run.id) }
                    }
                }
                .prismButton(.secondary)
                if run.conversationID != nil {
                    Button(L10n.keepOSReplayRun) {
                        Task {
                            await keepOS.replayRun(id: run.id)
                            router.coworkMode = .home
                        }
                    }
                    .prismButton(.secondary)
                }
                if let taskID = run.taskID {
                    Button(L10n.keepOSForkTask) {
                        _ = try? keepOS.forkTask(id: taskID)
                        router.coworkMode = .tasks
                    }
                    .prismButton(.compact)
                    let siblings = keepOS.runsForTask(taskID)
                    if siblings.count >= 2 {
                        Text(L10n.keepOSCompareRuns)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                        ForEach(siblings.prefix(2)) { sibling in
                            Text(sibling.status.rawValue)
                                .font(.ps(10, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background {
                                    Capsule().fill(PrismTheme.surfaceMuted.opacity(0.5))
                                }
                        }
                    }
                }
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.3))
        }
    }

    private func taskTitle(for id: UUID?) -> String? {
        guard let id else { return nil }
        return keepOS.tasks.first { $0.id == id }?.title
    }
}
