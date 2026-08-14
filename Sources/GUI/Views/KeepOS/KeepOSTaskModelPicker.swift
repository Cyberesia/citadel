import SwiftUI

struct KeepOSModelChoice: Identifiable, Hashable {
    enum Kind: Hashable {
        case ollama
        case cloud
        case mlx
    }

    let kind: Kind
    let providerID: String
    let modelID: String
    let title: String
    let subtitle: String
    let compatible: Bool
    let reason: String?

    var id: String { "\(kind)-\(providerID)-\(modelID)" }
}

struct KeepOSTaskModelPicker: View {
    @EnvironmentObject var cowork: CoworkState
    let taskTitle: String
    var onCancel: () -> Void
    var onRun: () -> Void
    @State private var selectedID: String?
    @State private var autoSwitchNote: String?
    @State private var isAdopting = true

    private var choices: [KeepOSModelChoice] {
        KeepOSModelChoice.catalog(from: cowork)
    }

    private var compatible: [KeepOSModelChoice] {
        choices.filter(\.compatible)
    }

    private var incompatible: [KeepOSModelChoice] {
        choices.filter { !$0.compatible }
    }

    private var selected: KeepOSModelChoice? {
        choices.first { $0.id == selectedID && $0.compatible }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.keepOSPickModelTitle)
                    .font(.ps(16, weight: .bold))
                Text(L10n.keepOSPickModelBody)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(taskTitle)
                    .font(.ps(11, weight: .medium))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .lineLimit(2)
                if let autoSwitchNote {
                    Text(autoSwitchNote)
                        .font(.ps(12, weight: .medium))
                        .foregroundStyle(PrismTheme.textPrimary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(PrismTheme.accent.opacity(0.14))
                        }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.keepOSToolsGuidanceTitle)
                        .font(.ps(11, weight: .semibold))
                    Text(L10n.keepOSToolsGuidanceBody)
                        .font(.ps(11))
                        .foregroundStyle(PrismTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(PrismTheme.surfaceMuted.opacity(0.4))
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isAdopting && compatible.isEmpty && incompatible.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                            Text(L10n.keepOSDetectingModels)
                                .font(.ps(12))
                                .foregroundStyle(PrismTheme.textSecondary)
                        }
                        .padding(.vertical, 8)
                    }
                    if !compatible.isEmpty {
                        section(L10n.keepOSCompatibleModels, items: compatible, selectable: true)
                    } else if !isAdopting {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.keepOSNeededModelsTitle)
                                .font(.ps(12, weight: .semibold))
                            Text(L10n.keepOSNoCompatibleModels)
                                .font(.ps(12))
                                .foregroundStyle(PrismTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(PrismTheme.signalDeny.opacity(0.12))
                        }
                    }
                    if !incompatible.isEmpty {
                        section(L10n.keepOSIncompatibleModels, items: incompatible, selectable: false)
                    }
                }
            }
            .frame(maxHeight: 360)

            HStack {
                Spacer()
                Button(L10n.t("Cancel", "Annuler"), action: onCancel)
                    .prismButton(.secondary)
                Button(L10n.keepOSRunWithModel) {
                    Task { await confirm() }
                }
                .prismButton(.primary)
                .disabled(selected == nil || isAdopting)
            }
        }
        .padding(24)
        .frame(width: 480)
        .onAppear {
            Task { await adoptPreferredModel() }
        }
    }

    private func adoptPreferredModel() async {
        isAdopting = true
        defer { isAdopting = false }
        await cowork.waitForBootstrapIfNeeded()
        await cowork.refreshOllamaModels()
        await cowork.refreshMcpServers()
        guard let preferred = KeepOSModelChoice.preferred(
            from: KeepOSModelChoice.catalog(from: cowork),
            currentModelID: cowork.selectedModelID
        ) else {
            selectedID = nil
            autoSwitchNote = nil
            return
        }
        selectedID = preferred.id
        let alreadyOnPreferred = cowork.selectedModelID == preferred.modelID
            && (preferred.kind != .cloud || cowork.selectedProviderID == preferred.providerID)
            && cowork.activeModelSupportsTools
        if alreadyOnPreferred {
            await cowork.enableDefaultToolsForTaskAndApply()
            autoSwitchNote = L10n.keepOSUsingCompatibleModel
            return
        }
        await apply(preferred)
        autoSwitchNote = L10n.keepOSSwitchedToModel(preferred.title)
    }

    private func apply(_ choice: KeepOSModelChoice) async {
        switch choice.kind {
        case .ollama:
            await cowork.selectOllamaModel(choice.modelID)
        case .cloud:
            await cowork.selectCloudModel(providerID: choice.providerID, model: choice.modelID)
        case .mlx:
            return
        }
        await cowork.enableDefaultToolsForTaskAndApply()
    }

    private func section(_ title: String, items: [KeepOSModelChoice], selectable: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.ps(10, weight: .bold))
                .foregroundStyle(PrismTheme.textTertiary)
            ForEach(items) { item in
                row(item, selectable: selectable)
            }
        }
    }

    private func row(_ item: KeepOSModelChoice, selectable: Bool) -> some View {
        Button {
            guard selectable else { return }
            selectedID = item.id
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selectable && selectedID == item.id ? "checkmark.circle.fill" : "circle")
                    .font(.ps(14, weight: .semibold))
                    .foregroundStyle(selectable ? PrismTheme.accent : PrismTheme.textTertiary.opacity(0.45))
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.ps(12, weight: .semibold))
                        .foregroundStyle(selectable ? PrismTheme.textPrimary : PrismTheme.textTertiary)
                    Text(item.subtitle)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textTertiary)
                    if let reason = item.reason {
                        Text(reason)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.signalDeny.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(PrismTheme.surfaceMuted.opacity(selectable && selectedID == item.id ? 0.7 : 0.35))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        selectable && selectedID == item.id ? PrismTheme.accent.opacity(0.55) : Color.clear,
                        lineWidth: 1
                    )
            }
            .opacity(selectable ? 1 : 0.72)
        }
        .buttonStyle(PrismHandButtonStyle())
        .disabled(!selectable)
        .help(item.reason ?? item.subtitle)
    }

    private func confirm() async {
        guard let selected else { return }
        isAdopting = true
        defer { isAdopting = false }
        await apply(selected)
        onRun()
    }
}

extension KeepOSModelChoice {
    @MainActor
    static func catalog(from cowork: CoworkState) -> [KeepOSModelChoice] {
        var items: [KeepOSModelChoice] = []
        var seen = Set<String>()

        func append(_ item: KeepOSModelChoice) {
            guard seen.insert(item.id).inserted else { return }
            items.append(item)
        }

        for model in cowork.ollamaChatModels {
            let tools = model.supportsTools
                || CoworkModelToolSupport.heuristicForModelName(model.name)
            let display = CoworkUserFacing.modelDisplay(
                providerID: cowork.selectedProviderID,
                rawModel: model.name,
                providers: cowork.providers
            )
            append(KeepOSModelChoice(
                kind: .ollama,
                providerID: "ollama",
                modelID: model.name,
                title: display.alias,
                subtitle: "Ollama · \(model.name)",
                compatible: tools,
                reason: tools ? nil : L10n.keepOSIncompatibleNoTools
            ))
        }

        for provider in cowork.providers where provider.enabled != false {
            let base = provider.baseURL.lowercased()
            let platform = provider.platform.lowercased()
            let isMLX = base.contains(":8765") || base.contains("mlx") || platform == "mlx"
            let isOllama = base.contains("11434") || base.contains("/ollama") || platform == "ollama"
            if isMLX { continue }

            let label = CoworkUserFacing.providerLabel(
                platform: provider.platform,
                name: provider.name,
                providerID: provider.id
            )

            if isOllama {
                for model in provider.models {
                    let tools = CoworkModelToolSupport.heuristicForModelName(model)
                    let display = CoworkUserFacing.modelDisplay(
                        providerID: provider.id,
                        rawModel: model,
                        providers: cowork.providers
                    )
                    append(KeepOSModelChoice(
                        kind: .ollama,
                        providerID: "ollama",
                        modelID: model,
                        title: display.alias,
                        subtitle: "Ollama · \(model)",
                        compatible: tools,
                        reason: tools ? nil : L10n.keepOSIncompatibleNoTools
                    ))
                }
                continue
            }

            for model in provider.models {
                let compatible = CoworkModelToolSupport.supportsToolsForProvider(
                    platform: provider.platform,
                    baseURL: provider.baseURL,
                    modelID: model
                )
                let display = CoworkUserFacing.modelDisplay(
                    providerID: provider.id,
                    rawModel: model,
                    providers: cowork.providers
                )
                append(KeepOSModelChoice(
                    kind: .cloud,
                    providerID: provider.id,
                    modelID: model,
                    title: display.alias,
                    subtitle: label,
                    compatible: compatible,
                    reason: compatible ? nil : L10n.keepOSIncompatibleNoTools
                ))
            }
        }

        for model in cowork.mlxInstalledModels {
            append(KeepOSModelChoice(
                kind: .mlx,
                providerID: "mlx",
                modelID: model.id,
                title: model.displayName,
                subtitle: "Native MLX · \(model.sizeLabel)",
                compatible: false,
                reason: L10n.keepOSIncompatibleMLX
            ))
        }

        return items
    }

    /// Current compatible model if it can run tools; otherwise Qwen on Ollama, then any Ollama with tools, then cloud.
    static func preferred(from choices: [KeepOSModelChoice], currentModelID: String?) -> KeepOSModelChoice? {
        let ok = choices.filter(\.compatible)
        if let current = currentModelID,
           let match = ok.first(where: { $0.modelID == current }) {
            return match
        }
        if let qwen = ok.first(where: { $0.kind == .ollama && $0.modelID.lowercased().contains("qwen") }) {
            return qwen
        }
        if let ollama = ok.first(where: { $0.kind == .ollama }) {
            return ollama
        }
        return ok.first
    }
}
