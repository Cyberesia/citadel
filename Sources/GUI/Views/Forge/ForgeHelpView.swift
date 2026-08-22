import SwiftUI

struct ForgeHelpView: View {
    @EnvironmentObject var forge: ForgeState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var query = ""
    @State private var selectedID: String?

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 260)
            Divider().opacity(0.35)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 720, minHeight: 480)
        .onAppear {
            if selectedID == nil {
                selectedID = forge.helpTopicID
                    ?? contextual.first?.id
                    ?? ForgeHelpCatalog.all.first?.id
            }
        }
    }

    private var contextual: [ForgeHelpArticle] {
        ForgeHelpCatalog.articles(forModeRaw: router.forgeMode.rawValue, query: query)
    }

    private var browse: [ForgeHelpArticle] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            var seen = Set<String>()
            var list: [ForgeHelpArticle] = []
            for article in contextual + ForgeHelpCatalog.all where seen.insert(article.id).inserted {
                list.append(article)
            }
            return list
        }
        return ForgeHelpCatalog.all.filter { $0.matches(q) }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.forgeHelpTitle)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Button {
                    forge.showHelp = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.ps(11, weight: .semibold))
                }
                .buttonStyle(PrismHandButtonStyle())
                .accessibilityLabel(L10n.forgeCancel)
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(PrismTheme.textTertiary)
                TextField(L10n.forgeHelpSearch, text: $query)
                    .textFieldStyle(.plain)
                    .font(.ps(12))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(PrismTheme.surfaceMuted.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if browse.isEmpty {
                        Text(L10n.forgeHelpNoResults)
                            .font(.ps(12))
                            .foregroundStyle(PrismTheme.textSecondary)
                            .padding(8)
                    } else {
                        ForEach(browse) { article in
                            Button {
                                selectedID = article.id
                            } label: {
                                Text(article.resolvedTitle())
                                    .font(.ps(12, weight: selectedID == article.id ? .semibold : .regular))
                                    .foregroundStyle(PrismTheme.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selectedID == article.id ? PrismTheme.accentSoft : Color.clear)
                                    }
                            }
                            .buttonStyle(PrismHandButtonStyle())
                            .accessibilityLabel(article.resolvedTitle())
                        }
                    }
                }
            }
        }
        .padding(14)
    }

    private var detail: some View {
        Group {
            if let article = ForgeHelpCatalog.all.first(where: { $0.id == selectedID }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(article.resolvedTitle())
                            .font(.ps(20, weight: .bold))
                        Text(article.resolvedBody())
                            .font(.ps(13))
                            .foregroundStyle(PrismTheme.textSecondary)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(L10n.forgeHelpPick)
                    .foregroundStyle(PrismTheme.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
