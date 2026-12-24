import SwiftUI

/// Unified main window — Fortress (network) + Cowork. Classic Monitor UI is retired;
/// `AppState` remains the firewall control plane for helper / NE / alerts / Settings.
struct CitadelShellView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var cowork: CoworkState
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var forge: ForgeState
    let fortress: FortressViewModel
    @EnvironmentObject var router: CitadelShellRouter
    @AppStorage("citadel.locale") private var localeRaw = CitadelLocale.current.rawValue
    @AppStorage("citadel.fortress.summaryBarVisible") private var summaryBarVisible = true
    @State private var palette: ExtractedPalette = .defaultPalette

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                LivingCanvas(palette: palette) {
                    VStack(spacing: 16) {
                        header
                        VStack(spacing: 10) {
                            mainPanel
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            if router.section == .fortress && router.fortressMode == .activity {
                                summaryBar
                            }
                        }
                    }
                    .padding(.leading, 20)
                    .padding(.trailing, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }

                if cowork.activeConfirmation != nil {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        CoworkConfirmationSheet()
                            .environmentObject(cowork)
                            .environmentObject(router)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .zIndex(300)
                    .animation(.spring(response: 0.34, dampingFraction: 0.86), value: cowork.activeConfirmation?.callID)
                }

                if keepOS.showCommandBar {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture { keepOS.showCommandBar = false }
                        .zIndex(400)
                    KeepOSCommandBar(isPresented: $keepOS.showCommandBar)
                        .environmentObject(keepOS)
                        .environmentObject(cowork)
                        .environmentObject(router)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .zIndex(401)
                }
            }
            .animation(.easeInOut(duration: 0.22), value: summaryBarVisible)
            .onAppear {
                updatePalette()
                fortress.setPresentationActive(router.section == .fortress)
            }
            .onChange(of: router.section) { _, section in
                updatePalette()
                fortress.setPresentationActive(section == .fortress)
            }
            .onChange(of: router.fortressMode) { _ in updatePalette() }
            .onChange(of: router.coworkMode) { mode in
                cowork.closeConversation()
                if mode != .teams {
                    cowork.closeTeam()
                }
                updatePalette()
            }
            .onChange(of: router.forgeMode) { mode in
                forge.mode = mode
            }
            .onChange(of: forge.mode) { mode in
                if router.section == .forge && router.forgeMode != mode {
                    router.forgeMode = mode
                }
            }
        }
        .frame(minWidth: 1000, minHeight: 640)
        .prismGlobalInteraction()
        .preferredColorScheme(.dark)
        .tint(PrismTheme.accent)
        .id("\(localeRaw)-\(state.fontScale)")
        .onChange(of: localeRaw) { _, raw in
            if let locale = CitadelLocale(rawValue: raw) {
                CitadelLocale.setCurrent(locale)
            }
        }
    }

    /// The richest header that fits the window: the nav bar gives up labels step by step instead
    /// of truncating them, and the subtitle shows whenever there is room left for it.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(CitadelShellNavBar.Density.allCases, id: \.self) { density in
                headerRow(density, showsSubtitle: true)
                headerRow(density, showsSubtitle: false)
            }
        }
    }

    private func headerRow(_ density: CitadelShellNavBar.Density, showsSubtitle: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Citadel")
                    .font(.ps(22, weight: .bold, design: .rounded))
                    .foregroundStyle(PrismTheme.textPrimary)
                    .lineLimit(1)
                if showsSubtitle {
                    Text(headerSubtitle)
                        .font(.ps(11))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer()
            CitadelShellNavBar(
                expandedSection: $router.section,
                fortressMode: $router.fortressMode,
                coworkMode: $router.coworkMode,
                forgeMode: $router.forgeMode,
                density: density,
                onKeepHelp: router.section == .cowork ? {
                    cowork.keepHelpTopicID = contextualHelpTopic
                    cowork.showKeepHelp = true
                } : nil,
                onFortressHelp: router.section == .fortress ? {
                    state.fortressHelpTopicID = fortressHelpTopic
                    state.showFortressHelp = true
                } : nil,
                onForgeHelp: router.section == .forge ? {
                    forge.helpTopicID = forgeHelpTopic
                    forge.showHelp = true
                } : nil
            )
            // The title and the bar would otherwise split the width evenly, squeezing the labels.
            .layoutPriority(1)
        }
    }

    /// Status bar under the Activity panel, or the button that brings it back. They get their own
    /// row: floating over the panel, they covered the map legend and the end of the lists.
    @ViewBuilder
    private var summaryBar: some View {
        if summaryBarVisible {
            FortressSummaryBar(vm: fortress, onHide: { summaryBarVisible = false })
                .environmentObject(state)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            Button {
                summaryBarVisible = true
            } label: {
                Label(L10n.showSummaryBar, systemImage: "eye.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.ps(11, weight: .semibold))
                    .foregroundStyle(PrismTheme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .prismGlass(cornerRadius: 999, padding: 0)
            }
            .buttonStyle(PrismHandButtonStyle())
            .help(L10n.showSummaryBar)
            .accessibilityLabel(L10n.showSummaryBar)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var fortressHelpTopic: String {
        switch router.fortressMode {
        case .activity: return "fortress-what-is"
        case .suspects: return "fortress-suspects"
        case .history: return "fortress-history"
        case .rules: return "fortress-rules"
        case .settings: return "fortress-protection"
        }
    }

    private var forgeHelpTopic: String {
        switch router.forgeMode {
        case .studio: return "forge-studio"
        case .auteur: return "forge-auteur"
        case .edit: return "forge-edit"
        case .library: return "forge-what"
        case .models: return "forge-models"
        case .queue: return "forge-resources"
        }
    }

    private var contextualHelpTopic: String {
        switch router.coworkMode {
        case .missionControl: return "ask-start"
        case .projects, .goals, .tasks, .memory, .workflows, .analytics: return "ask-start"
        case .home: return "ask-start"
        case .sessions: return "sessions"
        case .assistants: return "assistants"
        case .teams: return "teams"
        case .tools: return "tools-mcp"
        case .schedule: return "schedule"
        case .agents: return "agents-what"
        case .research, .director, .factory: return "ask-start"
        }
    }

    private var headerSubtitle: String {
        switch router.section {
        case .fortress:
            switch router.fortressMode {
            case .activity: return L10n.fortressNetworkActivity
            case .suspects: return L10n.fortressSuspectsTitle
            case .history: return L10n.fortressHistoryTitle
            case .rules: return L10n.fortressRulesTitle
            case .settings: return L10n.fortressSettingsTitle
            }
        case .cowork:
            switch router.coworkMode {
            case .missionControl: return "\(L10n.keep) · \(L10n.keepOSMissionControl)"
            case .home: return L10n.keepSubtitleAsk
            case .projects: return "\(L10n.keep) · \(L10n.keepOSProjects)"
            case .goals: return "\(L10n.keep) · \(L10n.keepOSGoals)"
            case .tasks: return "\(L10n.keep) · \(L10n.keepOSTasks)"
            case .memory: return "\(L10n.keep) · \(L10n.keepOSMemory)"
            case .workflows: return "\(L10n.keep) · \(L10n.keepOSWorkflows)"
            case .analytics: return "\(L10n.keep) · \(L10n.keepOSAnalytics)"
            case .sessions: return "\(L10n.keep) · \(L10n.coworkSessions)"
            case .assistants: return "\(L10n.keep) · \(L10n.coworkAssistants)"
            case .teams: return "\(L10n.keep) · \(L10n.coworkTeams)"
            case .tools: return "\(L10n.keep) · \(L10n.coworkTools)"
            case .schedule: return "\(L10n.keep) · \(L10n.coworkSchedule)"
            case .agents: return "\(L10n.keep) · \(L10n.coworkAgents)"
            case .research: return "\(L10n.keep) · \(L10n.keepOSResearch)"
            case .director: return "\(L10n.keep) · \(L10n.keepOSDirector)"
            case .factory: return "\(L10n.keep) · \(L10n.keepOSFactory)"
            }
        case .forge:
            return "\(L10n.forge) · \(L10n.forgeSubtitle)"
        }
    }

    @ViewBuilder
    private var mainPanel: some View {
        Group {
            switch router.section {
            case .fortress:
                fortressPanel
            case .cowork:
                coworkPanel
            case .forge:
                ForgeRootView()
                    .environmentObject(forge)
                    .environmentObject(router)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A page wider than the window stops at the panel's edge instead of pushing the tabs out.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .prismGlass(cornerRadius: 28, padding: 0)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var fortressPanel: some View {
        Group {
            switch router.fortressMode {
            case .activity:
                FortressShellView()
                    .environmentObject(fortress)
            case .suspects:
                FortressSuspectsView()
                    .environmentObject(fortress)
                    .environmentObject(state)
                    .environmentObject(router)
            case .history:
                FortressHistoryView()
                    .environmentObject(state)
            case .rules:
                FortressRulesView()
                    .environmentObject(fortress)
            case .settings:
                SettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $state.showFortressHelp) {
            FortressHelpView()
                .environmentObject(state)
                .environmentObject(router)
        }
    }

    @ViewBuilder
    private var coworkPanel: some View {
        ZStack(alignment: .top) {
            Group {
                if let conversationID = cowork.activeConversationID,
                   !keepOS.isConversationDetached(conversationID) {
                    CoworkConversationView()
                } else {
                    switch router.coworkMode {
                    case .missionControl:
                        MissionControlView()
                    case .home:
                        CoworkHomeView()
                    case .projects:
                        ProjectsView()
                    case .goals:
                        GoalsView()
                    case .tasks:
                        TasksView()
                    case .memory:
                        MemoryView()
                    case .workflows:
                        WorkflowStudioView()
                    case .analytics:
                        AnalyticsView()
                    case .sessions:
                        CoworkSessionsView()
                    case .teams:
                        CoworkTeamsView()
                    case .assistants:
                        CoworkAssistantsView()
                    case .tools:
                        CoworkMcpSettingsView()
                    case .schedule:
                        CoworkScheduledTasksView()
                    case .agents:
                        CoworkAgentSettingsView()
                    case .research:
                        ResearchWorkspaceView()
                    case .director:
                        VideoDirectorView()
                    case .factory:
                        AgentFactoryView()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            CoworkKeepActivityOverlay()
                .environmentObject(cowork)
                .frame(maxWidth: .infinity, alignment: .top)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $cowork.showProviderSheet) {
            CoworkProviderSheet()
                .environmentObject(cowork)
        }
        .sheet(isPresented: $cowork.showProvidersManager) {
            CoworkProvidersManagerView()
                .environmentObject(cowork)
        }
        .sheet(isPresented: $cowork.showMcpSheet) {
            CoworkMcpSettingsView(isModal: true)
                .environmentObject(cowork)
        }
        .sheet(isPresented: $cowork.showModelSwitchSheet) {
            CoworkModelSwitchSheet()
                .environmentObject(cowork)
        }
        .sheet(isPresented: $cowork.showKeepHelp) {
            KeepHelpView()
                .environmentObject(cowork)
                .environmentObject(router)
                .prismSheetChrome(minWidth: 760, minHeight: 520)
        }
        .sheet(item: Binding(
            get: { keepOS.inspectingRunID.map(IdentifiedUUID.init) },
            set: { keepOS.inspectingRunID = $0?.id }
        )) { wrapper in
            AutonomousRunInspector(runID: wrapper.id)
                .environmentObject(keepOS)
                .environmentObject(cowork)
        }
    }

    private func updatePalette() {
        // Do not wrap in withAnimation — that also animates the fortress/Keep
        // panel swap and can leave Activity stuck at a half-height glass frame.
        switch router.section {
        case .cowork:
            palette = ExtractedPalette(
                primary: Color(red: 0.10, green: 0.08, blue: 0.20),
                secondary: PrismTheme.dominantMid,
                accent: Color(red: 0.55, green: 0.38, blue: 1.0)
            ).tempered(blend: 0.26)
        case .forge:
            palette = ExtractedPalette(
                primary: Color(red: 0.08, green: 0.11, blue: 0.12),
                secondary: PrismTheme.dominantMid,
                accent: Color(red: 0.42, green: 0.62, blue: 0.56)
            ).tempered(blend: 0.22)
        case .fortress:
            switch router.fortressMode {
            case .activity:
                palette = ExtractedPalette(
                    primary: Color(red: 0.14, green: 0.10, blue: 0.08),
                    secondary: PrismTheme.dominantMid,
                    accent: PrismTheme.accent
                ).tempered(blend: 0.24)
            case .suspects:
                palette = ExtractedPalette(
                    primary: Color(red: 0.16, green: 0.08, blue: 0.08),
                    secondary: PrismTheme.dominantMid,
                    accent: PrismTheme.signalDeny
                ).tempered(blend: 0.22)
            case .history:
                palette = ExtractedPalette(
                    primary: Color(red: 0.10, green: 0.11, blue: 0.14),
                    secondary: PrismTheme.dominantMid,
                    accent: PrismTheme.accentSecondary
                ).tempered(blend: 0.22)
            case .rules:
                palette = ExtractedPalette(
                    primary: Color(red: 0.18, green: 0.10, blue: 0.14),
                    secondary: PrismTheme.dominantMid,
                    accent: PrismTheme.accent
                ).tempered(blend: 0.24)
            case .settings:
                palette = ExtractedPalette(
                    primary: Color(red: 0.10, green: 0.12, blue: 0.16),
                    secondary: PrismTheme.surfaceMuted,
                    accent: PrismTheme.accentSecondary
                ).tempered(blend: 0.20)
            }
        }
    }
}

private struct IdentifiedUUID: Identifiable {
    let id: UUID
}
