import SwiftUI
import AppKit

struct ForgeProjectSidebar: View {
    @EnvironmentObject var forge: ForgeState
    @State private var renameID: UUID?
    @State private var renameText = ""
    @State private var confirmDelete: ForgeProject?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.forgeCurrentProject)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
                Spacer()
                Button {
                    forge.createProject(name: L10n.forgeNewProject, type: .freeform)
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(PrismHandButtonStyle())
                .accessibilityLabel(L10n.forgeNewProject)
                .help(L10n.forgeNewProject)
            }
            Button(L10n.forgeImportMedia) { importMedia() }
                .buttonStyle(PrismHandButtonStyle(kind: .compact))
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(forge.projects) { project in
                        Button {
                            forge.selectedProjectID = project.id
                        } label: {
                            HStack {
                                Image(systemName: "folder.fill")
                                    .font(.ps(10))
                                Text(project.name)
                                    .font(.ps(12, weight: forge.selectedProjectID == project.id ? .semibold : .regular))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .foregroundStyle(PrismTheme.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(forge.selectedProjectID == project.id ? PrismTheme.accentSoft : Color.clear)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PrismHandButtonStyle())
                        .accessibilityLabel(project.name)
                        .contextMenu {
                            Button(L10n.forgeRename) {
                                renameID = project.id
                                renameText = project.name
                            }
                            Button(L10n.forgeDuplicate) { forge.duplicateProject(project.id) }
                            Button(L10n.forgeDelete, role: .destructive) { confirmDelete = project }
                        }
                    }
                }
            }
            if let history = forge.selectedProject?.generationHistory.prefix(8) {
                Text(L10n.forgeHistory)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
                ForEach(Array(history)) { entry in
                    Button {
                        forge.selectedAssetID = entry.resultAssetID
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.prompt)
                                .font(.ps(11))
                                .lineLimit(2)
                                .foregroundStyle(PrismTheme.textSecondary)
                            Text(entry.modelID ?? "")
                                .font(.ps(9))
                                .foregroundStyle(PrismTheme.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                    }
                    .buttonStyle(PrismHandButtonStyle())
                    .accessibilityLabel(entry.prompt)
                }
            }
        }
        .padding(12)
        .sheet(item: Binding(
            get: { renameID.map { RenameToken(id: $0) } },
            set: { renameID = $0?.id }
        )) { token in
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.forgeRename).font(.ps(14, weight: .semibold))
                TextField(L10n.forgeRename, text: $renameText)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button(L10n.forgeCancel) { renameID = nil }
                        .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                    Button(L10n.forgeRename) {
                        forge.renameProject(token.id, to: renameText)
                        renameID = nil
                    }
                    .buttonStyle(PrismHandButtonStyle(kind: .primary))
                }
            }
            .padding(20)
            .frame(width: 320)
        }
        .confirmationDialog(L10n.forgeDeleteConfirm, isPresented: Binding(
            get: { confirmDelete != nil },
            set: { if !$0 { confirmDelete = nil } }
        ), titleVisibility: .visible) {
            Button(L10n.forgeDelete, role: .destructive) {
                if let id = confirmDelete?.id { forge.deleteProject(id) }
                confirmDelete = nil
            }
            Button(L10n.forgeCancel, role: .cancel) { confirmDelete = nil }
        }
    }

    private func importMedia() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .movie, .audio, .mpeg4Movie, .mp3, .wav, .png, .jpeg]
        panel.begin { response in
            guard response == .OK else { return }
            forge.importMedia(urls: panel.urls)
        }
    }
}

private struct RenameToken: Identifiable {
    var id: UUID
}

struct ForgeTimelineView: View {
    @EnvironmentObject var forge: ForgeState
    @State private var zoom: Double = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.forgeAuteurAssembly)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
                Spacer()
                Slider(value: $zoom, in: 4...24)
                    .frame(width: 120)
            }
            GeometryReader { geo in
                let clips = forge.selectedProject?.timeline.clips ?? []
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(PrismTheme.surfaceMuted.opacity(0.45))
                    ForEach(clips) { clip in
                        let x = clip.range.start.seconds * zoom
                        let w = max(8, clip.range.duration.seconds * zoom)
                        Button {
                            forge.selectedAssetID = clip.assetID
                            forge.selectedShotID = clip.shotID
                        } label: {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(clip.lane == .audio ? PrismTheme.accentSecondary.opacity(0.35) : PrismTheme.accent.opacity(0.35))
                                .overlay(alignment: .leading) {
                                    Text(clip.lane == .audio ? L10n.forgeSourceSoundtrack : "\(Int(clip.range.start.seconds))s")
                                        .font(.ps(9, weight: .medium))
                                        .padding(.horizontal, 6)
                                        .foregroundStyle(PrismTheme.textPrimary)
                                }
                        }
                        .buttonStyle(PrismHandButtonStyle())
                        .frame(width: w, height: clip.lane == .audio ? 22 : 36)
                        .offset(x: x, y: clip.lane == .audio ? 44 : 8)
                        .accessibilityLabel(clip.lane == .audio ? L10n.forgeSourceSoundtrack : L10n.forgeModalityVideo)
                    }
                }
                .frame(width: max(geo.size.width, (clips.map { $0.range.end.seconds }.max() ?? 10) * zoom + 40), height: 80)
            }
            .frame(height: 88)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}

struct ForgeRootView: View {
    @EnvironmentObject var forge: ForgeState
    @EnvironmentObject var router: CitadelShellRouter

    var body: some View {
        Group {
            switch forge.mode {
            case .studio: ForgeStudioView()
            case .auteur: ForgeAuteurView()
            case .edit: ForgeEditView()
            case .library: ForgeLibraryView()
            case .queue: ForgeQueueView()
            case .models: ForgeModelsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            Task { await forge.start() }
        }
        .alert(L10n.forge, isPresented: Binding(
            get: { forge.alertMessage != nil },
            set: { if !$0 { forge.alertMessage = nil } }
        )) {
            Button(L10n.forgeCancel, role: .cancel) { forge.alertMessage = nil }
        } message: {
            Text(forge.alertMessage ?? "")
        }
        .alert(L10n.forgeMemoryWarning, isPresented: $forge.memoryWarning) {
            Button(L10n.forgeGenerateAnyway) { forge.generateAnyway() }
            Button(L10n.forgeAdjust) { forge.confirmMemoryAdjustment() }
            Button(L10n.forgeCancel, role: .cancel) { forge.dismissMemoryWarning(keepSettings: false) }
        }
        .sheet(item: $forge.installFailure) { failure in
            ForgeInstallFailureSheet(failure: failure)
                .environmentObject(forge)
        }
        .sheet(isPresented: $forge.showHelp) {
            ForgeHelpView()
                .environmentObject(forge)
                .environmentObject(router)
                .prismSheetChrome(minWidth: 720, minHeight: 480)
        }
        .onChange(of: forge.jobs.count) { _ in
            forge.attachJobResultsToShots()
        }
    }
}
