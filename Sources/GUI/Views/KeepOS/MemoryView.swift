import SwiftUI

struct MemoryView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @State private var selectedID: UUID?

    var body: some View {
        HStack(spacing: 0) {
            memoryList
                .frame(width: 340)
            Divider().opacity(0.3)
            detail
                .frame(maxWidth: .infinity)
        }
    }

    private var memoryList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.keepOSMemory)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Text("\(keepOS.filteredMemories.count)")
                    .font(.ps(11, weight: .medium))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            TextField(L10n.keepOSAskCitadelPlaceholder, text: $keepOS.memoryQuery)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 16)

            KeepOSProjectContextBar()
                .padding(.horizontal, 16)

            if keepOS.filteredMemories.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.keepOSNoMemories)
                        .font(.ps(13, weight: .semibold))
                    Text(L10n.keepOSNoMemoriesBody)
                        .font(.ps(11))
                        .foregroundStyle(PrismTheme.textSecondary)
                }
                .padding(16)
                Spacer()
            } else {
                List(selection: $selectedID) {
                    ForEach(keepOS.filteredMemories) { memory in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(memory.type.rawValue)
                                    .font(.ps(9, weight: .bold))
                                    .foregroundStyle(PrismTheme.accentSecondary)
                                if memory.pinned {
                                    Image(systemName: "pin.fill")
                                        .font(.ps(8))
                                        .foregroundStyle(PrismTheme.accent)
                                }
                            }
                            Text(memory.content)
                                .font(.ps(12))
                                .lineLimit(3)
                        }
                        .tag(Optional(memory.id))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let id = selectedID, let memory = keepOS.memories.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(memory.content)
                        .font(.ps(14))
                        .foregroundStyle(PrismTheme.textPrimary)
                    HStack(spacing: 8) {
                        badge(memory.type.rawValue)
                        badge(memory.tier.rawValue)
                        if let project = keepOS.projectName(for: memory.projectID) {
                            badge(project)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.keepOSProvenance)
                            .font(.ps(11, weight: .semibold))
                            .foregroundStyle(PrismTheme.textTertiary)
                        Text(prettyProvenance(memory.provenanceJSON))
                            .font(.ps(11, design: .monospaced))
                            .foregroundStyle(PrismTheme.textSecondary)
                            .textSelection(.enabled)
                    }
                    HStack {
                        Button(L10n.keepOSPinMemory) {
                            try? keepOS.pinMemory(id: memory.id, pinned: !memory.pinned)
                        }
                        .prismButton(.secondary)
                        Button(L10n.keepOSForgetMemory) {
                            try? keepOS.forgetMemory(id: memory.id)
                            selectedID = nil
                        }
                        .prismButton(.compact)
                    }
                }
                .padding(24)
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 28))
                    .foregroundStyle(PrismTheme.accentSecondary)
                Text(L10n.keepOSAskCitadel)
                    .font(.ps(16, weight: .semibold))
                Text(L10n.keepOSAskCitadelPlaceholder)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.ps(10, weight: .medium))
            .foregroundStyle(PrismTheme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background {
                Capsule().fill(PrismTheme.surfaceMuted.opacity(0.5))
            }
    }

    private func prettyProvenance(_ json: String) -> String {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]),
              let text = String(data: pretty, encoding: .utf8) else {
            return json
        }
        return text
    }
}
