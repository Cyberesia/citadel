import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ResearchWorkspaceView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var opportunities: [KeepOSOpportunity] = []
    @State private var selectedID: UUID?
    @State private var importError: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.keepOSResearch)
                    .font(.ps(16, weight: .bold))
                Text(L10n.t(
                    "Import search performance JSON. Connector stays read-only and optional.",
                    "Importez un JSON de performance de recherche. Le connecteur reste en lecture seule."
                ))
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textSecondary)
                Button(L10n.t("Import search data", "Importer les données")) { importJSON() }
                    .prismButton(.primary)
                if let importError {
                    Text(importError).font(.ps(11)).foregroundStyle(PrismTheme.signalDeny)
                }
                if opportunities.isEmpty {
                    Text(L10n.keepOSNotConfigured)
                        .font(.ps(12))
                        .foregroundStyle(PrismTheme.textTertiary)
                } else {
                    List(opportunities, selection: $selectedID) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.query).font(.ps(12, weight: .medium))
                            Text(item.reason).font(.ps(10)).foregroundStyle(PrismTheme.textTertiary)
                        }
                        .tag(Optional(item.id))
                    }
                    .listStyle(.plain)
                }
            }
            .frame(width: 320)
            .padding(16)
            Divider().opacity(0.3)
            detail
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let selected = opportunities.first(where: { $0.id == selectedID }) {
            VStack(alignment: .leading, spacing: 12) {
                Text(selected.query).font(.ps(18, weight: .bold))
                Text(selected.reason).font(.ps(12)).foregroundStyle(PrismTheme.textSecondary)
                metric("Impressions", selected.impressions)
                metric("Clicks", selected.clicks)
                if let ctr = selected.ctr { labeled("CTR", String(format: "%.2f%%", ctr * 100)) }
                if let position = selected.position { labeled("Position", String(format: "%.1f", position)) }
                HStack {
                    Button(L10n.t("Create task", "Créer une tâche")) {
                        _ = try? keepOS.createTask(title: "Research: \(selected.query)")
                        router.coworkMode = .tasks
                    }
                    .prismButton(.primary)
                    Button(L10n.t("Create goal", "Créer un objectif")) {
                        _ = try? keepOS.createGoal(objective: "Content for \(selected.query)")
                        router.coworkMode = .goals
                    }
                    .prismButton(.secondary)
                }
                Spacer()
            }
            .padding(24)
        } else {
            Text(L10n.t("Select an opportunity", "Choisir une opportunité"))
                .foregroundStyle(PrismTheme.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func metric(_ label: String, _ value: Int?) -> some View {
        labeled(label, value.map(String.init) ?? L10n.keepOSNotReported)
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.ps(11)).foregroundStyle(PrismTheme.textSecondary)
            Spacer()
            Text(value).font(.ps(11, weight: .medium))
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        guard panel.runModal() == .OK, let url = panel.url,
              let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([SearchRowDTO].self, from: data) else {
            importError = L10n.keepOSNotConfigured
            return
        }
        importError = nil
        let engine = KeepOSOpportunityEngine()
        opportunities = engine.analyze(rows.map {
            KeepOSSearchRow(query: $0.query, page: $0.page ?? "", impressions: $0.impressions, clicks: $0.clicks, ctr: $0.ctr, position: $0.position)
        })
    }

    private struct SearchRowDTO: Decodable {
        var query: String
        var page: String?
        var impressions: Int
        var clicks: Int
        var ctr: Double
        var position: Double
    }
}
