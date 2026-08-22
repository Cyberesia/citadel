import SwiftUI
import AppKit

struct AutonomousRunInspector: View {
    let runID: UUID
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @State private var tab: InspectorTab = .run
    @State private var steer = ""

    enum InspectorTab: String, CaseIterable {
        case run, terminal, workspace, events, verification, artifacts
    }

    private var run: KeepOSRun? {
        keepOS.runs.first { $0.id == runID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Picker("", selection: $tab) {
                Text("Run").tag(InspectorTab.run)
                Text("Terminal").tag(InspectorTab.terminal)
                Text("Workspace").tag(InspectorTab.workspace)
                Text("Events").tag(InspectorTab.events)
                Text("Verification").tag(InspectorTab.verification)
                Text("Artifacts").tag(InspectorTab.artifacts)
            }
            .pickerStyle(.segmented)
            .padding(12)
            Divider().opacity(0.2)
            ScrollView {
                content
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 640, minHeight: 480)
    }

    @ViewBuilder
    private var header: some View {
        if let run {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(run.autonomous.objective.isEmpty ? (keepOS.tasks.first { $0.id == run.taskID }?.title ?? "Run") : run.autonomous.objective)
                        .font(.ps(16, weight: .bold))
                    Text(statusLabel(run))
                        .font(.ps(11, weight: .medium))
                        .foregroundStyle(statusColor(run))
                }
                Spacer()
                Button(L10n.keepOSDetach) { try? keepOS.detachRun(id: run.id) }
                    .prismButton(.secondary)
                    .disabled(run.autonomous.detached)
                Button(L10n.keepOSAttach) { Task { await keepOS.attachRun(id: run.id) } }
                    .prismButton(.secondary)
                if run.status == .paused {
                    Button(L10n.keepOSResume) { Task { await keepOS.resumeRun(id: run.id) } }
                        .prismButton(.primary)
                } else {
                    Button(L10n.keepOSPause) { try? keepOS.pauseRun(id: run.id) }
                        .prismButton(.secondary)
                }
                Button(L10n.keepOSStop) { try? keepOS.stopRun(id: run.id) }
                    .prismButton(.secondary)
            }
            .padding(16)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let run {
            switch tab {
            case .run: runTab(run)
            case .terminal: terminalTab(run)
            case .workspace: workspaceTab(run)
            case .events: eventsTab(run)
            case .verification: KeepOSGateProgressView(gates: run.autonomous.qualityGates)
            case .artifacts: artifactsTab(run)
            }
        }
    }

    private func runTab(_ run: KeepOSRun) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            labeled("Objective", run.autonomous.objective)
            labeled("Status", statusLabel(run))
            labeled("Current", run.autonomous.currentStep.isEmpty ? "—" : run.autonomous.currentStep)
            labeled("Agent", run.agentID ?? "—")
            labeled("Model", run.modelID ?? "—")
            labeled("Elapsed", elapsed(run))
            labeled("Iterations", "\(run.autonomous.iterations)")
            labeled("Tokens", tokenLine(run.autonomous.tokenUsage))
            if !run.autonomous.routingExplanation.isEmpty {
                labeled(L10n.keepOSWhyThisModel, run.autonomous.routingExplanation)
            }
            KeepOSGateProgressView(gates: run.autonomous.qualityGates)
            HStack {
                TextField(L10n.keepOSSteer, text: $steer)
                    .textFieldStyle(.roundedBorder)
                Button(L10n.keepOSSteer) {
                    try? keepOS.steerRun(id: run.id, instruction: steer)
                    steer = ""
                }
                .prismButton(.secondary)
                .disabled(steer.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func terminalTab(_ run: KeepOSRun) -> some View {
        let steps = run.timeline.filter { $0.name.contains("shell") || $0.name.contains("command") || $0.name.contains("tool") }
        return VStack(alignment: .leading, spacing: 8) {
            if steps.isEmpty {
                Text(L10n.keepOSNotConfigured)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(steps) { step in
                    Text("\(step.name)  \(step.detail)")
                        .font(.ps(11, design: .monospaced))
                }
            }
        }
    }

    private func workspaceTab(_ run: KeepOSRun) -> some View {
        let files = KeepOSRunWorkspace.listFiles(runID: run.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button(L10n.keepOSOpenWorkspace) {
                NSWorkspace.shared.open(KeepOSRunWorkspace.root(for: run.id))
            }
            .prismButton(.secondary)
            if files.isEmpty {
                Text(run.autonomous.workspacePath.isEmpty ? L10n.keepOSNotConfigured : "No files yet")
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(files, id: \.path) { url in
                    Text(url.lastPathComponent)
                        .font(.ps(11, design: .monospaced))
                }
            }
        }
    }

    private func eventsTab(_ run: KeepOSRun) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(keepOS.events.filter { $0.runID == run.id }.prefix(40)) { event in
                HStack(alignment: .top) {
                    Text(event.timestamp, style: .time)
                        .font(.ps(10, design: .monospaced))
                        .foregroundStyle(PrismTheme.textTertiary)
                    Text(event.name)
                        .font(.ps(11, weight: .medium))
                    Text(event.detail)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            ForEach(run.timeline) { step in
                Text("\(step.name) — \(step.detail)")
                    .font(.ps(11))
            }
        }
    }

    private func artifactsTab(_ run: KeepOSRun) -> some View {
        let items = keepOS.artifacts.filter { $0.runID == run.id }
        return VStack(alignment: .leading, spacing: 8) {
            if items.isEmpty {
                Text(L10n.t("No artifacts yet", "Aucun artefact"))
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(items) { artifact in
                    VStack(alignment: .leading) {
                        Text(artifact.title).font(.ps(12, weight: .semibold))
                        if let path = artifact.path {
                            Text(path).font(.ps(10, design: .monospaced)).foregroundStyle(PrismTheme.textTertiary)
                        }
                    }
                }
            }
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.ps(10, weight: .semibold)).foregroundStyle(PrismTheme.textTertiary)
            Text(value).font(.ps(12))
        }
    }

    private func statusLabel(_ run: KeepOSRun) -> String {
        if run.status == .gateFailed || run.autonomous.qualityGates.contains(where: { $0.status == .failed }) && run.status.isActive {
            return run.status == .autonomous ? L10n.keepOSContinuing : L10n.keepOSGateFailed
        }
        if run.autonomous.detached { return L10n.keepOSDetached }
        return run.status.rawValue
    }

    private func statusColor(_ run: KeepOSRun) -> Color {
        if run.status == .gateFailed { return PrismTheme.signalDeny }
        if run.status == .needsUser { return .orange }
        if run.status.isActive { return PrismTheme.accent }
        return PrismTheme.textTertiary
    }

    private func elapsed(_ run: KeepOSRun) -> String {
        let end = run.endedAt ?? Date()
        let seconds = Int(end.timeIntervalSince(run.startedAt))
        return "\(seconds / 60)m \(seconds % 60)s"
    }

    private func tokenLine(_ usage: KeepOSTokenUsage) -> String {
        guard usage.isReported else { return L10n.keepOSNotReported }
        let input = usage.inputTokens.map(String.init) ?? L10n.keepOSNotReported
        let output = usage.outputTokens.map(String.init) ?? L10n.keepOSNotReported
        return "in \(input) · out \(output)"
    }
}

struct KeepOSGateProgressView: View {
    let gates: [KeepOSQualityGate]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.keepOSQualityGates)
                .font(.ps(12, weight: .semibold))
            if gates.isEmpty {
                Text(L10n.keepOSNotConfigured)
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textTertiary)
            } else {
                ForEach(gates) { gate in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: icon(gate.status))
                            .foregroundStyle(color(gate.status))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(gate.title)
                                .font(.ps(12, weight: .medium))
                            if !gate.evidence.isEmpty {
                                Text(gate.evidence)
                                    .font(.ps(10))
                                    .foregroundStyle(PrismTheme.textSecondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func icon(_ status: KeepOSGateStatus) -> String {
        switch status {
        case .passed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        case .pending: return "circle"
        case .unavailable, .notConfigured: return "minus.circle"
        }
    }

    private func color(_ status: KeepOSGateStatus) -> Color {
        switch status {
        case .passed: return .green
        case .failed: return PrismTheme.signalDeny
        case .pending: return PrismTheme.accent
        case .unavailable, .notConfigured: return PrismTheme.textTertiary
        }
    }
}
