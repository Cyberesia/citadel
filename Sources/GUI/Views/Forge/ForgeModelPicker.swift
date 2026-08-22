import SwiftUI
import AppKit

/// Keep-style model control: button + popover with select, install, and license.
struct ForgeModelPicker: View {
    @EnvironmentObject var forge: ForgeState
    @ObservedObject private var library = CoworkMLXModelLibrary.shared
    let modality: ForgeModality
    @State private var showPopover = false

    var body: some View {
        Button { showPopover.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: "cube.fill")
                    .font(.ps(11, weight: .semibold))
                Text(selectedName)
                    .font(.ps(12, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.ps(9, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            .foregroundStyle(PrismTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(PrismTheme.surfaceMuted.opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(PrismTheme.textTertiary.opacity(0.25), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PrismHandButtonStyle())
        .popover(isPresented: $showPopover, arrowEdge: .bottom) {
            ForgeModelPickerPanel(modality: modality, onDismiss: { showPopover = false })
                .environmentObject(forge)
                .prismPopoverChrome(width: 360, maxHeight: 420)
        }
        .accessibilityLabel(L10n.forgeSelectModel)
        .help(L10n.forgeSelectModel)
        .onAppear {
            Task { await forge.refreshAvailability() }
        }
        .onChange(of: library.activeDownloadState) { state in
            if state == .idle {
                Task { await forge.refreshAvailability() }
            }
        }
    }

    private var selectedName: String {
        forge.registry.descriptor(id: forge.draft.modelID ?? "")?.displayName ?? L10n.forgeSelectModel
    }
}

struct ForgeModelPickerPanel: View {
    @EnvironmentObject var forge: ForgeState
    @ObservedObject private var library = CoworkMLXModelLibrary.shared
    let modality: ForgeModality
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.forgeSelectModel)
                .font(.ps(12, weight: .semibold))
                .foregroundStyle(PrismTheme.textSecondary)
            if library.downloadError != nil {
                ForgeDownloadErrorBanner()
            }
            let models = forge.visibleModels(for: modality)
            if models.isEmpty {
                Text(L10n.forgeNoRunnableModels)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(models) { model in
                            ForgeModelPickerRow(model: model) {
                                forge.selectModel(model)
                                onDismiss()
                            }
                        }
                    }
                }
                .scrollIndicators(.visible)
                .frame(maxHeight: 280)
            }
            Button(L10n.forgeOpenModels) {
                forge.mode = .models
                onDismiss()
            }
            .buttonStyle(PrismHandButtonStyle(kind: .secondary))
        }
    }
}

struct ForgeModelPickerRow: View {
    @EnvironmentObject var forge: ForgeState
    let model: ForgeModelDescriptor
    var onSelect: () -> Void

    var body: some View {
        let selected = forge.draft.modelID == model.id
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.displayName)
                    .font(.ps(12, weight: .semibold))
                    .foregroundStyle(PrismTheme.textPrimary)
                Text(forge.installationState(for: model).label)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textTertiary)
                if let variant = model.variants.first {
                    Text(variant.resourceSummary)
                        .font(.ps(9))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .lineLimit(2)
                }
                if let reason = forge.availability[model.id]?.reason, forge.installationState(for: model) != .ready {
                    Text(reason)
                        .font(.ps(9))
                        .foregroundStyle(PrismTheme.textSecondary)
                        .lineLimit(3)
                }
                if let repo = model.huggingFaceRepoID {
                    Text(repo)
                        .font(.ps(9, design: .monospaced))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)

            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(PrismTheme.accent)
                    .padding(.top, 2)
            }
            ForgeModelInstallActions(model: model, compact: true)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(selected ? 0.65 : 0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(selected ? PrismTheme.accent.opacity(0.5) : Color.clear, lineWidth: 1)
                )
        )
        .prismClickable()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.displayName)
        .accessibilityValue(forge.installationState(for: model).label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ForgeDownloadErrorBanner: View {
    @EnvironmentObject var forge: ForgeState
    @ObservedObject private var library = CoworkMLXModelLibrary.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(library.downloadError ?? forge.installFailure?.message ?? "")
                .font(.ps(11))
                .foregroundStyle(PrismTheme.signalDeny)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(L10n.forgeReviewModelLicense) { forge.openFailedInstallLicense() }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
                    .disabled(forge.installFailure?.repoID == nil && library.lastFailedRepoID == nil)
                Button(L10n.huggingFaceCreateToken) { forge.openHuggingFaceTokenSettings() }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
                    .help(L10n.huggingFaceTokenSettingsURL)
                Button(L10n.forgeRetryInstall) { forge.retryFailedInstall() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(PrismTheme.signalDeny.opacity(0.12))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(PrismTheme.signalDeny.opacity(0.35), lineWidth: 1)
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.forgeDownloadFailed)
        .accessibilityValue(library.downloadError ?? "")
    }
}

struct ForgeInstallFailureSheet: View {
    @EnvironmentObject var forge: ForgeState
    let failure: ForgeInstallFailure
    @State private var tokenDraft = ""
    @State private var hasStoredToken = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.forgeDownloadFailed)
                .font(.ps(16, weight: .semibold))
            Text(failure.message)
                .font(.ps(13))
                .foregroundStyle(PrismTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if failure.asksForToken {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.huggingFaceTokenLabel)
                        .font(.ps(11, weight: .semibold))
                        .foregroundStyle(PrismTheme.textTertiary)
                    SecureField(L10n.huggingFaceTokenPlaceholder, text: $tokenDraft)
                        .textFieldStyle(.roundedBorder)
                        .font(.ps(12, design: .monospaced))
                    if hasStoredToken, tokenDraft.isEmpty {
                        Text(L10n.huggingFaceTokenOnFile)
                            .font(.ps(10))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                }
            }
            HStack {
                Button(L10n.forgeReviewModelLicense) { forge.openFailedInstallLicense() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                if failure.asksForToken {
                    Button(L10n.huggingFaceCreateToken) { forge.openHuggingFaceTokenSettings() }
                        .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                        .help(L10n.huggingFaceTokenSettingsURL)
                }
                Spacer()
            }
            HStack {
                if failure.asksForToken {
                    Button(L10n.huggingFaceSaveAndRetry) {
                        forge.saveHuggingFaceTokenAndRetry(tokenDraft)
                    }
                    .buttonStyle(PrismHandButtonStyle(kind: .primary))
                    .disabled(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && !hasStoredToken)
                }
                Button(L10n.forgeRetryInstall) {
                    if failure.asksForToken {
                        forge.saveHuggingFaceTokenAndRetry(tokenDraft)
                    } else {
                        forge.retryFailedInstall()
                    }
                }
                .buttonStyle(PrismHandButtonStyle(kind: failure.asksForToken ? .secondary : .primary))
                .disabled(failure.asksForToken
                          && tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          && !hasStoredToken)
                Spacer()
                Button(L10n.forgeCancel) { forge.installFailure = nil }
                    .buttonStyle(PrismHandButtonStyle())
            }
        }
        .padding(20)
        .frame(minWidth: 460, maxWidth: 560)
        .prismSheetChrome(minWidth: 460, minHeight: 280)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.forgeDownloadFailed)
        .accessibilityValue(failure.message)
        .onAppear {
            if failure.asksForToken {
                hasStoredToken = CoworkHuggingFaceTokenStore.hasToken
            }
        }
    }
}

struct ForgeModelInstallActions: View {
    @EnvironmentObject var forge: ForgeState
    @ObservedObject private var library = CoworkMLXModelLibrary.shared
    let model: ForgeModelDescriptor
    var compact: Bool = false

    var body: some View {
        let repo = model.huggingFaceRepoID
        let busy = repo.map { library.activeDownloadRepoID == $0 } ?? false
        let installed = forge.availability[model.id]?.installed == true
        VStack(alignment: .trailing, spacing: 6) {
            if busy {
                ProgressView(value: library.downloadFraction)
                    .frame(width: compact ? 72 : 120)
                Button(L10n.forgeCancel) { forge.cancelInstall() }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
            } else if model.runtimeKind == .demo {
                EmptyView()
            } else if installed {
                if compact {
                    Button { forge.removeModel(model) } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(PrismTheme.signalDeny)
                    }
                    .buttonStyle(PrismHandButtonStyle())
                    .accessibilityLabel(L10n.forgeRemove)
                } else {
                    Button(L10n.forgeRemove) { forge.removeModel(model) }
                        .buttonStyle(PrismHandButtonStyle(kind: .compact))
                    Button(L10n.forgeReveal) {
                        if let repo { forge.installer.reveal(repoID: repo) }
                    }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
                }
            } else if model.offersInstall {
                Button {
                    forge.installModel(model)
                } label: {
                    Label(L10n.forgeInstallModel, systemImage: "arrow.down.circle")
                        .font(.ps(10, weight: .semibold))
                }
                .buttonStyle(PrismHandButtonStyle(kind: compact ? .plain : .compact))
                .foregroundStyle(PrismTheme.accent)
            }
        }
    }
}

struct ForgeLicenseButton: View {
    let model: ForgeModelDescriptor

    var body: some View {
        Button {
            ForgeModelInstallationManager.openLicense(model.license)
        } label: {
            HStack(spacing: 4) {
                Text(model.license.licenseName)
                    .underline(model.license.hasOpenableURL)
                if model.license.hasOpenableURL {
                    Image(systemName: "arrow.up.right")
                        .font(.ps(8, weight: .semibold))
                }
            }
            .foregroundStyle(model.license.hasOpenableURL ? PrismTheme.accent : PrismTheme.textTertiary)
        }
        .buttonStyle(PrismHandButtonStyle(kind: .compact))
        .disabled(!model.license.hasOpenableURL)
        .help(model.license.licenseURL ?? model.license.sourceURL ?? L10n.forgeReviewModelLicense)
        .accessibilityLabel(L10n.forgeReviewModelLicense)
    }
}

struct ForgeSourceButton: View {
    let model: ForgeModelDescriptor

    var body: some View {
        Menu {
            Button(model.source) {
                ForgeModelInstallationManager.openSource(model)
            }
            if let repo = model.huggingFaceRepoID {
                Button(repo) {
                    ForgeModelInstallationManager.openSource(model)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(model.source)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.ps(8, weight: .semibold))
            }
        }
        .buttonStyle(PrismHandButtonStyle())
        .disabled(!model.license.hasOpenableURL && model.huggingFaceRepoID == nil)
        .help(L10n.forgeOpenSource)
        .accessibilityLabel(L10n.forgeSource)
    }
}
