import SwiftUI

struct AgentFactoryView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var prompt = ""

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.keepOSFactory).font(.ps(16, weight: .bold))
                ForEach(keepOS.tasks.filter { $0.executionMode == .autonomous && $0.requiredCapabilities.contains(.code) }.suffix(12)) { task in
                    Button {
                        if let runID = task.runID {
                            keepOS.inspectingRunID = runID
                        }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(task.title).font(.ps(12, weight: .medium)).lineLimit(2)
                            Text(task.status.rawValue).font(.ps(10)).foregroundStyle(PrismTheme.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(PrismHandButtonStyle())
                }
                Spacer()
            }
            .frame(width: 260)
            .padding(16)
            Divider().opacity(0.3)
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("Describe a small utility", "Décrire un petit utilitaire"))
                    .font(.ps(16, weight: .bold))
                TextField(L10n.t("Build me a tiny dashboard…", "Construire un petit tableau de bord…"), text: $prompt, axis: .vertical)
                    .lineLimit(4...8)
                Text(L10n.t(
                    "Uses the current coding harness and selected model. Preview appears in the run workspace.",
                    "Utilise le harness de code et le modèle actuel. L’aperçu est dans l’espace du run."
                ))
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textSecondary)
                Button(L10n.t("Build", "Construire")) { build() }
                    .prismButton(.primary)
                    .disabled(prompt.trimmingCharacters(in: .whitespaces).isEmpty)
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            Divider().opacity(0.3)
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("Preview", "Aperçu"))
                    .font(.ps(13, weight: .semibold))
                if let run = keepOS.runs.first(where: { $0.autonomous.executionMode == .autonomous }) {
                    Text(run.autonomous.currentStep.isEmpty ? run.status.rawValue : run.autonomous.currentStep)
                        .font(.ps(12))
                    KeepOSGateProgressView(gates: run.autonomous.qualityGates)
                } else {
                    Text(L10n.keepOSNotConfigured)
                        .font(.ps(12))
                        .foregroundStyle(PrismTheme.textTertiary)
                }
                Spacer()
            }
            .padding(16)
            .frame(width: 280)
        }
    }

    private func build() {
        let title = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            var task = try keepOS.createTask(title: title)
            task.executionMode = .autonomous
            task.requiredCapabilities = [.code, .files, .shell]
            task.expectedOutput = "Working utility in the workspace"
            task.completionContract = [
                KeepOSContractItem(title: "Application builds", kind: .contentRequirements, requirement: "build,succeed")
            ]
            try keepOS.updateTask(task)
            prompt = ""
            router.coworkMode = .tasks
        } catch {
            keepOS.lastError = error.localizedDescription
        }
    }
}
