import SwiftUI

/// Triple-section shell navigation: Fortress (network) + Keep (agents) + Forge (media).
public struct CitadelShellNavBar: View {
    /// How much the bar gives up in a narrow window or at a large text size. The shell header
    /// picks the richest density that fits; the names of the tabs always stay.
    public enum Density: CaseIterable, Sendable {
        /// Every pill shows its icon and its label.
        case full
        /// The closed sections and the guide shrink to their icon.
        case compact
        /// "More" shrinks too, and pills give up some padding.
        case tight
        /// Tabs give up their icon as well.
        case namesOnly

        var labelsSections: Bool { self == .full }
        var labelsMore: Bool { self == .full || self == .compact }
        var iconsOnTabs: Bool { self != .namesOnly }
        var pillPadding: CGFloat { labelsMore ? 14 : 10 }
    }

    @Binding var expandedSection: CitadelNavSection
    @Binding var fortressMode: FortressShellMode
    @Binding var coworkMode: CoworkShellMode
    @Binding var forgeMode: ForgeShellMode
    var density: Density
    /// Opens Keep’s in-app guide (only shown while Keep is expanded).
    var onKeepHelp: (() -> Void)?
    /// Opens Fortress’s in-app guide (only shown while Fortress is expanded).
    var onFortressHelp: (() -> Void)?
    /// Opens Forge’s in-app guide (only shown while Forge is expanded).
    var onForgeHelp: (() -> Void)?

    public init(
        expandedSection: Binding<CitadelNavSection>,
        fortressMode: Binding<FortressShellMode>,
        coworkMode: Binding<CoworkShellMode>,
        forgeMode: Binding<ForgeShellMode>,
        density: Density = .full,
        onKeepHelp: (() -> Void)? = nil,
        onFortressHelp: (() -> Void)? = nil,
        onForgeHelp: (() -> Void)? = nil
    ) {
        _expandedSection = expandedSection
        _fortressMode = fortressMode
        _coworkMode = coworkMode
        _forgeMode = forgeMode
        self.density = density
        self.onKeepHelp = onKeepHelp
        self.onFortressHelp = onFortressHelp
        self.onForgeHelp = onForgeHelp
    }

    public var body: some View {
        HStack(spacing: 8) {
            if expandedSection == .fortress {
                expandedFortressGroup
            } else {
                compactPill(label: L10n.fortress, systemImage: "dot.scope") {
                    expandedSection = .fortress
                }
            }

            if expandedSection == .cowork {
                expandedKeepGroup
            } else {
                compactPill(label: L10n.keep, systemImage: "building.columns.fill") {
                    expandedSection = .cowork
                }
            }

            if expandedSection == .forge {
                expandedForgeGroup
            } else {
                compactPill(label: L10n.forge, systemImage: "sparkles.rectangle.stack.fill") {
                    expandedSection = .forge
                }
            }
        }
        .animation(PrismMotion.quick, value: expandedSection)
    }

    // MARK: - Fortress

    private var expandedFortressGroup: some View {
        HStack(spacing: 4) {
            ForEach(FortressShellMode.allCases) { mode in
                navButton(
                    label: mode.label,
                    systemImage: mode.systemImage,
                    isSelected: fortressMode == mode,
                    action: {
                        withAnimation(PrismMotion.quick) {
                            fortressMode = mode
                            expandedSection = .fortress
                        }
                    }
                )
            }

            if let onFortressHelp {
                guideButton(L10n.fortressHelpShort, title: L10n.fortressHelpTitle, action: onFortressHelp)
            }
        }
        .padding(4)
        .prismGlass(cornerRadius: 22, padding: 0)
        .transition(.scale.combined(with: .opacity))
    }

    // MARK: - Keep (spacer)

    private var expandedKeepGroup: some View {
        HStack(spacing: 4) {
            ForEach(CoworkShellMode.primaryCases) { mode in
                navButton(
                    label: mode.label,
                    systemImage: mode.systemImage,
                    isSelected: coworkMode == mode,
                    accent: keepAccentGradient,
                    action: {
                        withAnimation(PrismMotion.quick) {
                            coworkMode = mode
                            expandedSection = .cowork
                        }
                    }
                )
            }

            keepMoreMenu

            if let onKeepHelp {
                guideButton(L10n.keepHelpShort, title: L10n.keepHelpTitle, action: onKeepHelp)
            }
        }
        .padding(4)
        .prismGlass(cornerRadius: 22, padding: 0)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    @State private var keepMoreOpen = false

    private var keepMoreMenu: some View {
        Button {
            keepMoreOpen.toggle()
        } label: {
            pillContent(
                L10n.keepMore,
                systemImage: "ellipsis",
                weight: coworkMode.isAdvanced ? .semibold : .medium,
                showsLabel: density.labelsMore
            )
            .foregroundStyle(coworkMode.isAdvanced ? Color.white : PrismTheme.textSecondary)
            .padding(.horizontal, density.pillPadding)
            .padding(.vertical, 8)
            .background {
                if coworkMode.isAdvanced {
                    Capsule(style: .continuous)
                        .fill(keepAccentGradient)
                        .shadow(color: PrismTheme.accentGlow, radius: 8, y: 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PrismHandButtonStyle())
        .accessibilityLabel(L10n.keepMore)
        .help(L10n.keepMore)
        .popover(isPresented: $keepMoreOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(CoworkShellMode.advancedCases) { mode in
                    Button {
                        withAnimation(PrismMotion.quick) {
                            coworkMode = mode
                            expandedSection = .cowork
                        }
                        keepMoreOpen = false
                    } label: {
                        Label(mode.label, systemImage: mode.systemImage)
                            .font(.ps(12, weight: coworkMode == mode ? .semibold : .regular))
                            .foregroundStyle(
                                coworkMode == mode ? PrismTheme.textPrimary : PrismTheme.textSecondary
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PrismHandButtonStyle())
                }
            }
            .padding(6)
            .frame(minWidth: 188)
        }
    }

    // MARK: - Forge

    private var expandedForgeGroup: some View {
        HStack(spacing: 4) {
            ForEach(ForgeShellMode.primaryCases) { mode in
                navButton(
                    label: mode.label,
                    systemImage: mode.systemImage,
                    isSelected: forgeMode == mode,
                    accent: forgeAccentGradient,
                    action: {
                        withAnimation(PrismMotion.quick) {
                            forgeMode = mode
                            expandedSection = .forge
                        }
                    }
                )
            }

            forgeMoreMenu

            if let onForgeHelp {
                guideButton(L10n.forgeHelpShort, title: L10n.forgeHelpTitle, action: onForgeHelp)
            }
        }
        .padding(4)
        .prismGlass(cornerRadius: 22, padding: 0)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    @State private var forgeMoreOpen = false

    private var forgeMoreMenu: some View {
        Button {
            forgeMoreOpen.toggle()
        } label: {
            pillContent(
                L10n.forgeMore,
                systemImage: "ellipsis",
                weight: forgeMode.isSecondary ? .semibold : .medium,
                showsLabel: density.labelsMore
            )
            .foregroundStyle(forgeMode.isSecondary ? Color.white : PrismTheme.textSecondary)
            .padding(.horizontal, density.pillPadding)
            .padding(.vertical, 8)
            .background {
                if forgeMode.isSecondary {
                    Capsule(style: .continuous)
                        .fill(forgeAccentGradient)
                        .shadow(color: PrismTheme.accentGlow, radius: 8, y: 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PrismHandButtonStyle())
        .accessibilityLabel(L10n.forgeMore)
        .help(L10n.forgeMore)
        .popover(isPresented: $forgeMoreOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(ForgeShellMode.secondaryCases) { mode in
                    Button {
                        withAnimation(PrismMotion.quick) {
                            forgeMode = mode
                            expandedSection = .forge
                        }
                        forgeMoreOpen = false
                    } label: {
                        Label(mode.label, systemImage: mode.systemImage)
                            .font(.ps(12, weight: forgeMode == mode ? .semibold : .regular))
                            .foregroundStyle(
                                forgeMode == mode ? PrismTheme.textPrimary : PrismTheme.textSecondary
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PrismHandButtonStyle())
                    .accessibilityLabel(mode.label)
                }
            }
            .padding(6)
            .frame(minWidth: 188)
        }
    }

    private var forgeAccentGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.42, green: 0.62, blue: 0.56),
                Color(red: 0.78, green: 0.58, blue: 0.36)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var keepAccentGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.95, green: 0.55, blue: 0.28),
                Color(red: 0.85, green: 0.35, blue: 0.22)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: - Shared

    private func compactPill(
        label: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(PrismMotion.quick) { action() }
        } label: {
            pillContent(label, systemImage: systemImage, showsLabel: density.labelsSections)
                .foregroundStyle(PrismTheme.textSecondary)
                .padding(.horizontal, density.pillPadding)
                .padding(.vertical, 8)
                .background {
                    Capsule(style: .continuous)
                        .strokeBorder(PrismTheme.borderSubtle, lineWidth: 1)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PrismHandButtonStyle())
        .accessibilityLabel(label)
        .help(label)
        .prismGlass(cornerRadius: 22, padding: 0)
        .transition(.scale.combined(with: .opacity))
    }

    private func navButton(
        label: String,
        systemImage: String,
        isSelected: Bool,
        accent: LinearGradient = PrismTheme.accentGradient,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            pillContent(
                label,
                systemImage: systemImage,
                weight: isSelected ? .semibold : .medium,
                showsIcon: density.iconsOnTabs
            )
            .foregroundStyle(isSelected ? Color.white : PrismTheme.textSecondary)
            .padding(.horizontal, density.pillPadding)
            .padding(.vertical, 8)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(accent)
                        .shadow(color: PrismTheme.accentGlow, radius: 8, y: 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PrismHandButtonStyle())
        .accessibilityLabel(label)
        .help(label)
    }

    /// Quiet trailing control inside an expanded group — same rhythm as the tabs.
    private func guideButton(
        _ label: String,
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            pillContent(label, systemImage: "book.closed.fill", showsLabel: density.labelsSections)
                .foregroundStyle(PrismTheme.textSecondary)
                .padding(.horizontal, density.pillPadding - 2)
                .padding(.vertical, 8)
                .background {
                    Capsule(style: .continuous)
                        .strokeBorder(PrismTheme.borderSubtle.opacity(0.55), lineWidth: 1)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PrismHandButtonStyle())
        .accessibilityLabel(title)
        .help(title)
    }

    /// Icon and label of a pill. The minimum height is a line of label text, so a pill reduced to
    /// its icon stays as tall as its neighbours.
    private func pillContent(
        _ label: String,
        systemImage: String,
        weight: Font.Weight = .medium,
        showsIcon: Bool = true,
        showsLabel: Bool = true
    ) -> some View {
        HStack(spacing: 6) {
            if showsIcon {
                Image(systemName: systemImage)
                    .font(.ps(11, weight: .semibold))
            }
            if showsLabel {
                Text(label)
                    .font(.ps(12, weight: weight))
                    .lineLimit(1)
            }
        }
        .frame(minHeight: 15 * AppFontScale.current)
    }
}
