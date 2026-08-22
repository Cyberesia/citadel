import SwiftUI

struct VideoDirectorView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var brief = ""
    @State private var selectedID: UUID?

    private var pipelines: [KeepOSPipelineRun] {
        keepOS.pipelines.filter { $0.verticalID == "video-director" }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.keepOSDirector)
                    .font(.ps(16, weight: .bold))
                TextField(L10n.t("Create a 60-second explainer about…", "Créer un explainer de 60 secondes sur…"), text: $brief, axis: .vertical)
                    .lineLimit(3...6)
                Button(L10n.t("Start pipeline", "Lancer le pipeline")) { start() }
                    .prismButton(.primary)
                    .disabled(brief.trimmingCharacters(in: .whitespaces).isEmpty)
                Button(L10n.t("Open in Forge", "Ouvrir dans Forge")) {
                    router.section = .forge
                    router.forgeMode = .auteur
                }
                .prismButton(.secondary)
                List(pipelines, selection: $selectedID) { pipeline in
                    VStack(alignment: .leading) {
                        Text(pipeline.title).font(.ps(12, weight: .medium))
                        Text(pipeline.updatedAt, style: .relative)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    .tag(Optional(pipeline.id))
                }
                .listStyle(.plain)
            }
            .frame(width: 300)
            .padding(16)
            Divider().opacity(0.3)
            if let id = selectedID, let pipeline = keepOS.pipelines.first(where: { $0.id == id }) {
                pipelineDetail(pipeline)
            } else {
                Text(L10n.t("Director uses Forge for render. Stages stay in Keep.", "La réalisation utilise Forge pour le rendu. Les étapes restent dans Keep."))
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func pipelineDetail(_ pipeline: KeepOSPipelineRun) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(pipeline.title).font(.ps(18, weight: .bold))
            ForEach(pipeline.stages) { stage in
                HStack {
                    Image(systemName: stage.locked ? "lock.fill" : (stage.status == .done ? "checkmark.circle.fill" : "circle"))
                        .foregroundStyle(stage.status == .done ? Color.green : PrismTheme.textTertiary)
                    Text(stage.title).font(.ps(12, weight: .medium))
                    Spacer()
                    Button(L10n.t("Rerun", "Relancer")) {
                        var updated = pipeline
                        updated.rerun(stageID: stage.id)
                        try? keepOS.updatePipeline(updated)
                    }
                    .disabled(stage.locked)
                    Button(stage.locked ? L10n.t("Unlock", "Déverrouiller") : L10n.t("Lock", "Verrouiller")) {
                        var updated = pipeline
                        updated.lock(stageID: stage.id, locked: !stage.locked)
                        try? keepOS.updatePipeline(updated)
                    }
                }
            }
            Spacer()
        }
        .padding(24)
    }

    private func start() {
        let title = brief.trimmingCharacters(in: .whitespacesAndNewlines)
        if let pipeline = try? keepOS.createPipeline(verticalID: "video-director", templateID: "explainer", title: title) {
            selectedID = pipeline.id
        }
        brief = ""
    }
}
