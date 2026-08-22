import SwiftUI

struct KeepOSControlRoomView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    let agent: CoworkManagedAgent?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(agent?.displayName ?? L10n.keepOSControlRoom)
                    .font(.ps(18, weight: .bold))
                healthRow
                metaGrid
                if let report = keepOS.doctorReport {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.keepOSDoctor)
                            .font(.ps(13, weight: .semibold))
                        ForEach(report.findings) { finding in
                            HStack {
                                Circle().fill(color(finding.state)).frame(width: 7, height: 7)
                                VStack(alignment: .leading) {
                                    Text(finding.title).font(.ps(12, weight: .medium))
                                    Text(finding.detail).font(.ps(10)).foregroundStyle(PrismTheme.textTertiary)
                                }
                            }
                        }
                    }
                }
                Button(L10n.keepOSDoctor) { keepOS.runDoctor() }
                    .prismButton(.primary)
            }
            .padding(24)
        }
    }

    private var healthRow: some View {
        let state = healthState
        return HStack {
            Circle().fill(color(state)).frame(width: 8, height: 8)
            Text(state.rawValue.uppercased())
                .font(.ps(11, weight: .bold))
            Spacer()
            Text(agent?.status ?? agent?.health ?? cowork.coreStatus.rawValue)
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }

    private var metaGrid: some View {
        VStack(alignment: .leading, spacing: 6) {
            row("Runtime", cowork.coreStatus.rawValue)
            row("Model", cowork.selectedModelID ?? L10n.keepOSNotReported)
            row("Profile", keepOS.profiles.first { $0.id == keepOS.selectedProfileID }?.name ?? "default")
            row("Sessions", "\(cowork.conversations.count)")
            row("Skills", cowork.selectedSkillIDs.isEmpty ? L10n.keepOSNotConfigured : "\(cowork.selectedSkillIDs.count)")
            row("MCP", cowork.selectedEnabledMcpCount == 0 ? L10n.keepOSNotConfigured : "\(cowork.selectedEnabledMcpCount)")
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.ps(11)).foregroundStyle(PrismTheme.textSecondary)
            Spacer()
            Text(value).font(.ps(11, weight: .medium))
        }
    }

    private var healthState: KeepOSHealthState {
        if cowork.coreStatus == .failed || cowork.coreStatus == .stopped { return .offline }
        if cowork.coreStatus == .starting { return .degraded }
        return .healthy
    }

    private func color(_ state: KeepOSHealthState) -> Color {
        switch state {
        case .healthy: return .green
        case .degraded, .updateAvailable, .restartRequired: return .orange
        case .offline, .authRequired: return PrismTheme.signalDeny
        }
    }
}
