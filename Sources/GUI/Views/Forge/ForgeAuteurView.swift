import SwiftUI
import AppKit

struct ForgeAuteurView: View {
    @EnvironmentObject var forge: ForgeState

    var body: some View {
        HStack(spacing: 0) {
            ForgeProjectSidebar()
                .frame(width: 220)
            Divider().opacity(0.25)
            VStack(spacing: 0) {
                intentBar
                Divider().opacity(0.25)
                if forge.selectedProject?.auteur.shots.isEmpty ?? true {
                    ForgeEmptyState(
                        title: L10n.forgeEmptyAuteur,
                        systemImage: "film.stack",
                        actionTitle: L10n.forgePlanProduction,
                        action: { forge.planAuteur() }
                    )
                } else {
                    storyboard
                    ForgeTimelineView()
                }
            }
        }
    }

    private var intentBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker(L10n.forgeCreate, selection: Binding(
                    get: { forge.selectedProject?.projectType ?? .musicVideo },
                    set: { type in forge.mutateProject { $0.projectType = type } }
                )) {
                    Text(L10n.forgeProjectMusicVideo).tag(ForgeProjectType.musicVideo)
                    Text(L10n.forgeProjectShortFilm).tag(ForgeProjectType.shortFilm)
                }
                .pickerStyle(.segmented)
                .prismSegmentedControl()
                Picker(L10n.forgeReviewMode, selection: Binding(
                    get: { forge.selectedProject?.auteur.reviewMode ?? .review },
                    set: { mode in forge.mutateProject { $0.auteur.reviewMode = mode } }
                )) {
                    Text(L10n.forgeReviewMode).tag(ForgeAuteurReviewMode.review)
                    Text(L10n.forgeAutomaticMode).tag(ForgeAuteurReviewMode.automatic)
                }
                Spacer()
                Button(L10n.forgeImportSong) { importSong() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                Button(L10n.forgePlanProduction) { forge.planAuteur() }
                    .buttonStyle(PrismHandButtonStyle(kind: .primary))
                    .disabled(forge.isBusy)
                Button(L10n.forgeRenderAll) { forge.renderUnlockedShots() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                Button(L10n.forgeAssemble) { forge.assembleTimeline() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
                Button(L10n.forgeExport) { forge.exportCurrentProject() }
                    .buttonStyle(PrismHandButtonStyle(kind: .secondary))
            }
            HStack(alignment: .top) {
                ForgeScrollablePromptField(
                    text: ideaBinding,
                    placeholder: L10n.forgeIdea,
                    minHeight: 56,
                    maxHeight: 96
                )
                TextField(L10n.forgeTone, text: toneBinding)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 160)
                TextField(L10n.forgeVisualStyle, text: styleBinding)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 180)
            }
            if let treatment = forge.selectedProject?.auteur.treatment, !treatment.isEmpty {
                Text(treatment)
                    .font(.ps(11))
                    .foregroundStyle(PrismTheme.textSecondary)
                    .lineLimit(3)
            }
            if let stage = forge.selectedProject?.auteur.stage {
                Text(stage.label)
                    .font(.ps(10, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
        }
        .padding(12)
    }

    private var storyboard: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(forge.selectedProject?.auteur.shots.sorted(by: { $0.order < $1.order }) ?? []) { shot in
                    shotCard(shot)
                }
            }
            .padding(12)
        }
    }

    private func shotCard(_ shot: ForgeShot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(shot.order)")
                    .font(.ps(12, weight: .bold, design: .rounded))
                Text(String(format: "%.1fs – %.1fs", shot.timelineRange.start.seconds, shot.timelineRange.end.seconds))
                    .font(.ps(10, design: .monospaced))
                    .foregroundStyle(PrismTheme.textTertiary)
                if let audio = shot.sourceAudioRange {
                    Text("\(L10n.forgeSourceSoundtrack) \(String(format: "%.2f–%.2f", audio.start.seconds, audio.end.seconds))")
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                }
                Spacer()
                Text(shot.status.rawValue)
                    .font(.ps(10, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            Text(shot.visualDescription.isEmpty ? shot.prompt : shot.visualDescription)
                .font(.ps(12))
                .foregroundStyle(PrismTheme.textPrimary)
            HStack {
                Button(shot.locked ? L10n.forgeUnlockShot : L10n.forgeLockShot) {
                    forge.lockShot(shot, locked: !shot.locked)
                }
                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                Button(L10n.forgeRenderShot) {
                    if let descriptor = forge.registry.descriptor(id: "forge.demo.video") ?? forge.selectedDescriptor {
                        forge.render(shot: shot, descriptor: descriptor)
                    }
                }
                .buttonStyle(PrismHandButtonStyle(kind: .compact))
                Button(L10n.forgeRetake) { forge.retake(shot: shot) }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
                Button(L10n.forgeDuplicate) { forge.duplicateShot(shot) }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
                Button(L10n.forgeDelete, role: .destructive) { forge.deleteShot(shot) }
                    .buttonStyle(PrismHandButtonStyle(kind: .compact))
            }
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.45))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(forge.selectedShotID == shot.id ? PrismTheme.accent.opacity(0.5) : PrismTheme.borderSubtle, lineWidth: 1)
                }
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture { forge.selectedShotID = shot.id }
        .prismClickable()
        .accessibilityLabel("Shot \(shot.order)")
        .accessibilityHint(shot.prompt)
    }

    private var ideaBinding: Binding<String> {
        Binding(
            get: { forge.selectedProject?.auteur.idea ?? "" },
            set: { value in forge.mutateProject { $0.auteur.idea = value } }
        )
    }

    private var toneBinding: Binding<String> {
        Binding(
            get: { forge.selectedProject?.auteur.tone ?? "" },
            set: { value in forge.mutateProject { $0.auteur.tone = value } }
        )
    }

    private var styleBinding: Binding<String> {
        Binding(
            get: { forge.selectedProject?.auteur.visualStyle ?? "" },
            set: { value in forge.mutateProject { $0.auteur.visualStyle = value } }
        )
    }

    private func importSong() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .mp3, .wav, .mpeg4Audio]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            forge.importMedia(urls: [url])
            forge.mutateProject { project in
                project.projectType = .musicVideo
                if let soundtrack = project.assets.last(where: { $0.kind.isAudio }) {
                    project.timeline.soundtrackAssetID = soundtrack.id
                }
            }
        }
    }
}

struct ForgeEditView: View {
    @EnvironmentObject var forge: ForgeState

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.forgeEdit)
                    .font(.ps(16, weight: .semibold))
                if let asset = forge.selectedAsset {
                    Text(asset.displayName)
                        .font(.ps(13, weight: .medium))
                    if let prompt = asset.provenance.prompt {
                        Text(prompt)
                            .font(.ps(11))
                            .foregroundStyle(PrismTheme.textSecondary)
                    }
                } else {
                    ForgeEmptyState(title: L10n.forgeEmptyStudio, systemImage: "slider.horizontal.3")
                }
                editButton(L10n.forgeRetake, .retake)
                editButton(L10n.forgeRelipsync, .relipsync)
                editButton(L10n.forgeRecast, .recast)
                editButton(L10n.forgeRepaint, .repaint)
                editButton(L10n.forgeOutpaint, .outpaint)
                editButton(L10n.forgeEditAnything, .editAnything)
                Spacer()
            }
            .padding(16)
            .frame(width: 240)
            Divider().opacity(0.25)
            VStack {
                if let assets = forge.selectedProject?.assets, !assets.isEmpty {
                    ForgeAssetGrid(assets: assets)
                    ForgeTimelineView()
                } else {
                    ForgeEmptyState(title: L10n.forgeEmptyLibrary, systemImage: "photo.on.rectangle")
                }
            }
        }
    }

    private func editButton(_ title: String, _ kind: ForgeEditOperationKind) -> some View {
        Button(title) { forge.applyEdit(kind) }
            .buttonStyle(PrismHandButtonStyle(kind: .secondary))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(title)
            .disabled(forge.selectedAsset == nil)
    }
}
