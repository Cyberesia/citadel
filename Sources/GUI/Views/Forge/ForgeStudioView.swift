import SwiftUI
import AppKit

struct ForgeStudioView: View {
    @EnvironmentObject var forge: ForgeState

    var body: some View {
        HStack(spacing: 0) {
            ForgeProjectSidebar()
                .frame(width: 240)
            Divider().opacity(0.25)
            VStack(spacing: 0) {
                ForgePromptComposer()
                Divider().opacity(0.25)
                if let assets = forge.selectedProject?.assets.filter({ $0.kind.isImage || $0.kind.isVideo || $0.kind.isAudio }), !assets.isEmpty {
                    ForgeAssetGrid(assets: assets)
                } else {
                    ForgeEmptyState(title: L10n.forgeEmptyStudio, systemImage: "sparkles.rectangle.stack")
                }
                ForgeTimelineView()
            }
            if forge.inspectorVisible {
                Divider().opacity(0.25)
                ForgeInspector()
                    .frame(width: 280)
            }
        }
    }
}

struct ForgeLibraryView: View {
    @EnvironmentObject var forge: ForgeState

    private var filtered: [ForgeAsset] {
        let assets = forge.projects.flatMap(\.assets)
        let q = forge.libraryQuery.lowercased()
        return assets.filter { asset in
            let kindOK = forge.libraryKind == nil || asset.kind == forge.libraryKind
            let queryOK = q.isEmpty || asset.displayName.lowercased().contains(q) || (asset.provenance.modelID?.lowercased().contains(q) ?? false)
            return kindOK && queryOK
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField(L10n.forgeSearch, text: $forge.libraryQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 260)
                Picker(L10n.forgeFilterAll, selection: Binding(
                    get: { forge.libraryKind },
                    set: { forge.libraryKind = $0 }
                )) {
                    Text(L10n.forgeFilterAll).tag(Optional<ForgeAssetKind>.none)
                    Text(L10n.forgeModalityImage).tag(Optional.some(ForgeAssetKind.generatedImage))
                    Text(L10n.forgeModalityVideo).tag(Optional.some(ForgeAssetKind.generatedVideo))
                    Text(L10n.forgeModalityMusic).tag(Optional.some(ForgeAssetKind.music))
                }
                .prismSegmentedControl()
                Spacer()
            }
            .padding(12)
            if filtered.isEmpty {
                ForgeEmptyState(title: L10n.forgeEmptyLibrary, systemImage: "square.grid.2x2")
            } else {
                ForgeAssetGrid(assets: filtered)
            }
        }
    }
}

struct ForgeQueueView: View {
    @EnvironmentObject var forge: ForgeState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.forgeQueue)
                    .font(.ps(16, weight: .semibold))
                Spacer()
                Button(L10n.forgeRemoveCompleted) {
                    Task {
                        try? await forge.jobsQueue.removeCompleted()
                        await forge.refreshJobs()
                    }
                }
                .buttonStyle(PrismHandButtonStyle(kind: .secondary))
            }
            .padding(16)
            if forge.jobs.isEmpty {
                ForgeEmptyState(title: L10n.forgeEmptyQueue, systemImage: "list.bullet.rectangle")
            } else {
                List(forge.jobs) { job in
                    HStack(alignment: .center, spacing: 12) {
                        ForgeJobProgressView(job: job)
                        Spacer()
                        if !job.status.isTerminal {
                            Button(L10n.forgeCancel) { forge.cancelJob(job.id) }
                                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                        }
                        if job.status == .failed || job.status == .interrupted {
                            Button(L10n.forgeRetry) { forge.retryJob(job.id) }
                                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                        }
                        if let assetID = job.resultAssetIDs.first {
                            Button(L10n.forgeOpenResult) { forge.selectedAssetID = assetID; forge.mode = .library }
                                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                        }
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityLabel(job.requestSummary)
                }
                .listStyle(.plain)
            }
        }
    }
}

struct ForgeModelsView: View {
    @EnvironmentObject var forge: ForgeState
    @ObservedObject private var library = CoworkMLXModelLibrary.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.forgeModels)
                    .font(.ps(16, weight: .semibold))
                TextField(L10n.forgeSearch, text: $forge.modelQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 240)
                Spacer()
            }
            .padding(16)
            if library.downloadError != nil {
                ForgeDownloadErrorBanner()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
            if forge.registry.matching(query: forge.modelQuery).isEmpty {
                ForgeEmptyState(title: L10n.forgeEmptyModels, systemImage: "cube")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(ForgeCatalogSection.allCases, id: \.self) { section in
                            let models = forge.registry.matching(query: forge.modelQuery).filter { $0.catalogSection == section }
                            if !models.isEmpty {
                                Text(section == .postProduction ? "\(section.label) · \(L10n.forgeLipSync)" : section.label)
                                    .font(.ps(12, weight: .semibold))
                                    .foregroundStyle(PrismTheme.textTertiary)
                                    .padding(.top, 16)
                                    .padding(.bottom, 4)
                                ForEach(models) { model in
                                    modelRow(model)
                                    Divider().opacity(0.25)
                                }
                            }
                        }
                        diagnostics
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.visible)
            }
        }
        .onAppear {
            Task { await forge.refreshAvailability() }
        }
        .onChange(of: library.activeDownloadState) { state in
            if state == .idle {
                Task { await forge.refreshAvailability() }
            }
        }
    }

    private func modelRow(_ model: ForgeModelDescriptor) -> some View {
        let state = forge.installationState(for: model)
        let estimate = model.variants.first?.estimate
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    forge.selectModel(model)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.displayName)
                            .font(.ps(13, weight: .semibold))
                        Text("\(model.modality.label) · \(model.family.rawValue)")
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(PrismHandButtonStyle())
                Text(state.label)
                    .font(.ps(10, weight: .semibold))
                    .foregroundStyle(state == .ready ? PrismTheme.signalAllow : PrismTheme.textSecondary)
            }
            Text(model.capabilities.map(\.rawValue).sorted().prefix(6).joined(separator: " · "))
                .font(.ps(10))
                .foregroundStyle(PrismTheme.textSecondary)
            if let estimate {
                Text("\(L10n.forgeMemoryGB) · \(ForgeByteFormat.gigabytes(estimate.unifiedMemoryBytes)) (\(L10n.forgeEstimate))")
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            ForEach(model.variants) { variant in
                HStack {
                    Text(variant.resourceSummary)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                    Spacer()
                    if let repo = variant.huggingFaceRepoID,
                       repo != model.huggingFaceRepoID,
                       !CoworkMLXHubCache.isRepoComplete(repo) {
                        Button(L10n.forgeInstallModel) {
                            forge.installModel(model, variant: variant)
                        }
                        .buttonStyle(PrismHandButtonStyle(kind: .compact))
                    }
                }
            }
            if let reason = forge.availability[model.id]?.reason {
                Text(reason)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            HStack(spacing: 12) {
                ForgeLicenseButton(model: model)
                ForgeSourceButton(model: model)
            }
            if let notes = model.notes {
                Text(notes)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            HStack {
                ForgeModelInstallActions(model: model, compact: false)
                if model.huggingFaceRepoID == nil, model.runtimeKind != .demo {
                    Text(L10n.forgeInstallNoPublicWeights)
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textTertiary)
                }
                Button(L10n.forgeCopyModelID) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.id, forType: .string)
                }
                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                Spacer()
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.displayName)
        .accessibilityValue(state.label)
    }

    private var diagnostics: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.forgeDiagnostics)
                .font(.ps(11, weight: .semibold))
                .foregroundStyle(PrismTheme.textTertiary)
            ForEach(forge.diagnostics.keys.sorted(), id: \.self) { key in
                if key != "lastError" || !(forge.diagnostics[key] ?? "").isEmpty {
                    Text("\(key): \(forge.diagnostics[key] ?? "")")
                        .font(.ps(10, design: .monospaced))
                        .foregroundStyle(PrismTheme.textSecondary)
                }
            }
        }
        .padding(.vertical, 16)
    }
}
