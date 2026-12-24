import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ForgeEmptyState: View {
    let title: String
    let systemImage: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.ps(28, weight: .semibold))
                .foregroundStyle(PrismTheme.textTertiary)
            Text(title)
                .font(.ps(13))
                .foregroundStyle(PrismTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrismHandButtonStyle(kind: .primary))
                    .accessibilityLabel(actionTitle)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}

struct ForgeJobProgressView: View {
    let job: ForgeJobRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(job.requestSummary)
                    .font(.ps(12, weight: .medium))
                    .foregroundStyle(PrismTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text(job.status.label)
                    .font(.ps(10, weight: .semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            ProgressView(value: min(max(job.progress, 0), 1))
                .tint(PrismTheme.accent)
            if let stage = job.stage {
                Text(stage.rawValue)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(job.requestSummary)
        .accessibilityValue(job.status.label)
    }
}

struct ForgeAssetGrid: View {
    @EnvironmentObject var forge: ForgeState
    let assets: [ForgeAsset]

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 10)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(assets) { asset in
                    Button {
                        forge.selectedAssetID = asset.id
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(PrismTheme.surfaceMuted)
                                .aspectRatio(16 / 10, contentMode: .fit)
                                .overlay {
                                    Image(systemName: icon(for: asset.kind))
                                        .foregroundStyle(PrismTheme.textTertiary)
                                }
                            Text(asset.displayName)
                                .font(.ps(11, weight: .medium))
                                .foregroundStyle(PrismTheme.textPrimary)
                                .lineLimit(1)
                            Text(asset.kind.rawValue)
                                .font(.ps(10))
                                .foregroundStyle(PrismTheme.textTertiary)
                        }
                        .padding(8)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(forge.selectedAssetID == asset.id ? PrismTheme.accentSoft : Color.clear)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            forge.selectedAssetID == asset.id ? PrismTheme.accent.opacity(0.5) : PrismTheme.borderSubtle,
                                            lineWidth: 1
                                        )
                                }
                        }
                    }
                    .buttonStyle(PrismHandButtonStyle())
                    .accessibilityLabel(asset.displayName)
                    .contextMenu {
                        Button(L10n.forgeAddToTimeline) { forge.addAssetToTimeline(asset) }
                        Button(L10n.forgeOpenInEdit) {
                            forge.selectedAssetID = asset.id
                            forge.mode = .edit
                        }
                        Button(L10n.forgeReveal) { forge.reveal(asset: asset) }
                        Button(L10n.forgeDelete, role: .destructive) { forge.deleteAsset(asset) }
                    }
                }
            }
            .padding(12)
        }
    }

    private func icon(for kind: ForgeAssetKind) -> String {
        if kind.isVideo { return "film" }
        if kind.isAudio { return "waveform" }
        return "photo"
    }
}

struct ForgePromptComposer: View {
    @EnvironmentObject var forge: ForgeState
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Each row wraps when the column is too narrow for its labels.
            ViewThatFits(in: .horizontal) {
                HStack {
                    modalityPicker
                    generationControls
                }
                VStack(alignment: .leading, spacing: 10) {
                    modalityPicker
                    HStack { generationControls }
                }
            }
            if let job = forge.activeGenerationJobs.first {
                ForgeJobProgressView(job: job)
            }
            if forge.draft.showEnhanced, forge.draft.enhancedPrompt != nil {
                ForgeScrollablePromptField(
                    text: enhancedPromptBinding,
                    placeholder: L10n.forgeEnhanced,
                    minHeight: 88,
                    maxHeight: 160
                )
            } else {
                ForgeScrollablePromptField(
                    text: $forge.draft.prompt,
                    placeholder: L10n.forgePrompt,
                    minHeight: 88,
                    maxHeight: 160
                )
            }
            if forge.draft.enhancedPrompt != nil {
                Picker(L10n.forgePrompt, selection: $forge.draft.showEnhanced) {
                    Text(L10n.forgeOriginal).tag(false)
                    Text(L10n.forgeEnhanced).tag(true)
                }
                .pickerStyle(.segmented)
                .prismSegmentedControl()
            }
            ViewThatFits(in: .horizontal) {
                HStack {
                    referenceControls
                    Spacer()
                    seedControls
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack { referenceControls }
                    HStack { seedControls }
                }
            }
        }
        .padding(12)
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isTargeted ? PrismTheme.accent.opacity(0.6) : Color.clear, lineWidth: 1)
        }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            _ = handleDrop(providers)
            return true
        }
    }

    private var modalityPicker: some View {
        Picker(L10n.forgeStudio, selection: $forge.draft.modality) {
            Text(L10n.forgeModalityImage).tag(ForgeModality.image)
            Text(L10n.forgeModalityVideo).tag(ForgeModality.video)
            Text(L10n.forgeModalityMusic).tag(ForgeModality.music)
            Text(L10n.forgeModalityVoice).tag(ForgeModality.voice)
        }
        .pickerStyle(.segmented)
        .prismSegmentedControl()
        .onChange(of: forge.draft.modality) { _ in
            forge.selectDefaultModel()
        }
    }

    @ViewBuilder
    private var generationControls: some View {
        ForgeModelPicker(modality: forge.draft.modality)
        Spacer()
        Button(L10n.forgeEnhancePrompt) { forge.enhancePrompt() }
            .buttonStyle(PrismHandButtonStyle(kind: .secondary))
            .accessibilityHint(L10n.forgeEnhancePrompt)
            .disabled(forge.isGenerating)
        Button(forge.isGenerating ? L10n.forgeGenerating : L10n.forgeGenerate) { forge.generate() }
            .buttonStyle(PrismHandButtonStyle(kind: .primary))
            .keyboardShortcut(.return, modifiers: [.command])
            .accessibilityLabel(L10n.forgeGenerate)
            .disabled(forge.isGenerating)
    }

    @ViewBuilder
    private var referenceControls: some View {
        Button(L10n.forgeAddReference) { pickReferences() }
            .buttonStyle(PrismHandButtonStyle(kind: .compact))
        Text("\(forge.draft.referenceURLs.count)")
            .font(.ps(10))
            .foregroundStyle(PrismTheme.textTertiary)
    }

    @ViewBuilder
    private var seedControls: some View {
        Text(L10n.forgeSeed)
            .font(.ps(10))
            .foregroundStyle(PrismTheme.textTertiary)
        TextField(L10n.forgeSeed, value: $forge.draft.seed, format: .number)
            .textFieldStyle(.roundedBorder)
            .frame(width: 90)
        Button(L10n.forgeRandomize) { forge.draft.seed = Int.random(in: 1...99_999) }
            .buttonStyle(PrismHandButtonStyle(kind: .compact))
        Toggle(L10n.forgeReuseSeed, isOn: $forge.draft.reuseSeed)
            .toggleStyle(PrismHandToggleStyle(kind: .checkbox))
            .font(.ps(10))
    }

    private func pickReferences() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .movie, .audio]
        panel.begin { response in
            guard response == .OK else { return }
            forge.draft.referenceURLs.append(contentsOf: panel.urls)
            forge.importMedia(urls: panel.urls)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let itemURL = item as? URL {
                    url = itemURL
                } else {
                    url = nil
                }
                guard let url else { return }
                DispatchQueue.main.async {
                    forge.draft.referenceURLs.append(url)
                    forge.importMedia(urls: [url])
                }
            }
        }
        return true
    }

    private var enhancedPromptBinding: Binding<String> {
        Binding(
            get: { forge.draft.enhancedPrompt ?? "" },
            set: { forge.draft.enhancedPrompt = $0 }
        )
    }
}

struct ForgeInspector: View {
    @EnvironmentObject var forge: ForgeState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.forgeInspector)
                    .font(.ps(12, weight: .semibold))
                    .foregroundStyle(PrismTheme.textSecondary)
                if let descriptor = forge.selectedDescriptor {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.forgeSelectModel)
                            .font(.ps(10, weight: .semibold))
                            .foregroundStyle(PrismTheme.textTertiary)
                        ForgeModelPicker(modality: forge.draft.modality)
                    }
                    inspectorLabeledRow(L10n.forgeSource) {
                        ForgeSourceButton(model: descriptor)
                    }
                    inspectorLabeledRow(L10n.forgeLicense) {
                        ForgeLicenseButton(model: descriptor)
                    }
                    inspectorLabeledRow(L10n.forgePrivacy) {
                        Text(privacyLabel(descriptor.privacy))
                            .font(.ps(12))
                            .foregroundStyle(PrismTheme.textPrimary)
                    }
                    ForgeModelInstallActions(model: descriptor, compact: false)
                    Text(L10n.forgeCapabilities)
                        .font(.ps(10, weight: .semibold))
                        .foregroundStyle(PrismTheme.textTertiary)
                    Text(descriptor.capabilities.map(\.rawValue).sorted().joined(separator: ", "))
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                    Picker(L10n.forgeParameters, selection: $forge.draft.preset) {
                        ForEach(ForgeResourcePreset.allCases, id: \.self) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .onChange(of: forge.draft.preset) { _ in forge.applyDefaultParameters() }
                    ForEach(visibleSpecs(descriptor)) { spec in
                        parameterControl(spec)
                    }
                } else {
                    Text(L10n.forgeEmptyModels)
                        .font(.ps(12))
                        .foregroundStyle(PrismTheme.textSecondary)
                }
                if let asset = forge.selectedAsset {
                    Divider().opacity(0.3)
                    Text(asset.displayName)
                        .font(.ps(12, weight: .semibold))
                    if let model = asset.provenance.modelID {
                        LabeledContent("Model", value: model)
                    }
                    if let seed = asset.provenance.seed {
                        LabeledContent(L10n.forgeSeed, value: String(seed))
                    }
                    HStack {
                        Button(L10n.forgeAddToTimeline) { forge.addAssetToTimeline(asset) }
                            .buttonStyle(PrismHandButtonStyle(kind: .compact))
                        Button(L10n.forgeOpenInEdit) { forge.mode = .edit }
                            .buttonStyle(PrismHandButtonStyle(kind: .compact))
                        Button(L10n.forgeReveal) { forge.reveal(asset: asset) }
                            .buttonStyle(PrismHandButtonStyle(kind: .compact))
                    }
                }
            }
            .padding(14)
        }
        .scrollIndicators(.visible)
    }

    private func inspectorLabeledRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textSecondary)
            Spacer(minLength: 8)
            content()
        }
    }

    private func privacyLabel(_ kind: ForgePrivacyKind) -> String {
        switch kind {
        case .local: return L10n.forgeLocal
        case .externalLocalRuntime: return L10n.forgeExternalRuntime
        case .remoteCloud: return L10n.forgeRemote
        }
    }

    private func visibleSpecs(_ descriptor: ForgeModelDescriptor) -> [ForgeParameterSpec] {
        descriptor.parameters.filter { spec in
            if spec.advanced { return false }
            if spec.id == "seed" { return false }
            if let capability = spec.requiredCapability {
                return descriptor.supports(capability)
            }
            return true
        }
    }

    @ViewBuilder
    private func parameterControl(_ spec: ForgeParameterSpec) -> some View {
        switch spec.kind {
        case .boolean:
            Toggle(spec.label, isOn: boolBinding(spec))
                .toggleStyle(PrismHandToggleStyle(kind: .checkbox))
        case .seed:
            HStack {
                Text(spec.label).font(.ps(11))
                Spacer()
                TextField(spec.label, value: $forge.draft.seed, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 80)
            }
        case .integer:
            HStack {
                Text(spec.label).font(.ps(11))
                Spacer()
                TextField(spec.label, value: intBinding(spec), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 80)
            }
        case .choice, .duration, .frameRate:
            if !spec.choices.isEmpty {
                choiceControl(spec)
            } else {
                sliderControl(spec)
            }
        case .decimal:
            sliderControl(spec)
        case .text:
            ForgeScrollablePromptField(
                text: stringBinding(spec),
                placeholder: spec.label,
                minHeight: 64,
                maxHeight: 110
            )
        case .image, .video, .audio:
            mediaPicker(spec)
        default:
            Text(spec.label)
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textSecondary)
        }
    }

    private func choiceControl(_ spec: ForgeParameterSpec) -> some View {
        let unit = unitSuffix(spec)
        return Picker(spec.label, selection: stringBinding(spec)) {
            ForEach(spec.choices, id: \.self) { choice in
                Text(unit.isEmpty ? choice : "\(choice) \(unit)").tag(choice)
            }
        }
        .help(choiceHelp(spec))
    }

    private func sliderControl(_ spec: ForgeParameterSpec) -> some View {
        let value = doubleBinding(spec).wrappedValue
        let unit = unitSuffix(spec)
        let lo = spec.minimum ?? 0
        let hi = max(lo + (spec.step ?? 0.1), spec.maximum ?? 10)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(spec.label).font(.ps(11))
                Spacer()
                Text(formattedValue(value, spec: spec, unit: unit))
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.textPrimary)
                    .monospacedDigit()
            }
            Slider(value: doubleBinding(spec), in: lo...hi, step: spec.step ?? 0.1)
            Text("\(formattedValue(lo, spec: spec, unit: unit)) – \(formattedValue(hi, spec: spec, unit: unit))")
                .font(.ps(10))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }

    private func mediaPicker(_ spec: ForgeParameterSpec) -> some View {
        HStack {
            Text(spec.label).font(.ps(11))
            Spacer()
            if let name = mediaFileName(spec) {
                Text(name)
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textSecondary)
                    .lineLimit(1)
            }
            Button(L10n.forgeChooseFile) { pickMedia(spec) }
                .buttonStyle(PrismHandButtonStyle(kind: .compact))
        }
    }

    private func unitSuffix(_ spec: ForgeParameterSpec) -> String {
        switch spec.kind {
        case .duration: return L10n.forgeSecondsUnit
        case .frameRate: return L10n.forgeFPSUnit
        default: return ""
        }
    }

    private func formattedValue(_ value: Double, spec: ForgeParameterSpec, unit: String) -> String {
        let number: String
        if spec.step == 1 || spec.kind == .duration && value == value.rounded() {
            number = String(Int(value.rounded()))
        } else {
            number = String(format: "%.1f", value)
        }
        return unit.isEmpty ? number : "\(number) \(unit)"
    }

    private func choiceHelp(_ spec: ForgeParameterSpec) -> String {
        if spec.kind == .duration, let min = spec.choices.first, let max = spec.choices.last {
            return "\(min)–\(max) \(L10n.forgeSecondsUnit)"
        }
        if spec.kind == .frameRate {
            return spec.choices.map { "\($0) \(L10n.forgeFPSUnit)" }.joined(separator: ", ")
        }
        return spec.choices.joined(separator: ", ")
    }

    private func mediaFileName(_ spec: ForgeParameterSpec) -> String? {
        let raw = stringBinding(spec).wrappedValue
        guard !raw.isEmpty else { return nil }
        return URL(fileURLWithPath: raw).lastPathComponent
    }

    private func pickMedia(_ spec: ForgeParameterSpec) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        switch spec.kind {
        case .image: panel.allowedContentTypes = [.image, .png, .jpeg]
        case .video: panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        case .audio: panel.allowedContentTypes = [.audio, .mp3, .wav]
        default: panel.allowedContentTypes = [.item]
        }
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            forge.draft.parameters[spec.id] = .text(url.path)
        }
    }

    private func boolBinding(_ spec: ForgeParameterSpec) -> Binding<Bool> {
        Binding(
            get: {
                if case .boolean(let v) = forge.draft.parameters[spec.id] { return v }
                if case .boolean(let v) = spec.default { return v }
                return false
            },
            set: { forge.draft.parameters[spec.id] = .boolean($0) }
        )
    }

    private func intBinding(_ spec: ForgeParameterSpec) -> Binding<Int> {
        Binding(
            get: {
                if case .integer(let v) = forge.draft.parameters[spec.id] { return v }
                if case .integer(let v) = spec.default { return v }
                return 0
            },
            set: { forge.draft.parameters[spec.id] = .integer($0) }
        )
    }

    private func doubleBinding(_ spec: ForgeParameterSpec) -> Binding<Double> {
        Binding(
            get: {
                if case .decimal(let v) = forge.draft.parameters[spec.id] { return v }
                if case .decimal(let v) = spec.default { return v }
                return spec.minimum ?? 0
            },
            set: { forge.draft.parameters[spec.id] = .decimal($0) }
        )
    }

    private func stringBinding(_ spec: ForgeParameterSpec) -> Binding<String> {
        Binding(
            get: {
                if case .text(let v) = forge.draft.parameters[spec.id] { return v }
                if case .choice(let v) = forge.draft.parameters[spec.id] { return v }
                if let value = forge.draft.parameters[spec.id]?.doubleValue {
                    if value == value.rounded() { return String(Int(value)) }
                    return String(value)
                }
                return spec.default?.stringValue ?? spec.choices.first ?? ""
            },
            set: { newValue in
                if spec.kind == .duration || spec.kind == .frameRate, let number = Double(newValue) {
                    forge.draft.parameters[spec.id] = spec.choices.isEmpty ? .decimal(number) : .choice(newValue)
                } else {
                    forge.draft.parameters[spec.id] = spec.kind == .choice || spec.kind == .duration || spec.kind == .frameRate
                        ? .choice(newValue)
                        : .text(newValue)
                }
            }
        )
    }
}
