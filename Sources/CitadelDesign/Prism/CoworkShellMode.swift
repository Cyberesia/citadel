import SwiftUI

/// Keep sub-navigation (expand when the Keep navbar group is active).
public enum CoworkShellMode: String, CaseIterable, Identifiable, Sendable {
    case missionControl
    case home
    case projects
    case goals
    case tasks
    case memory
    case workflows
    case analytics
    case sessions
    case teams
    case assistants
    case tools
    case schedule
    case agents
    case research
    case director
    case factory

    public var id: String { rawValue }

    /// Primary operational strip — Operations first.
    public static var primaryCases: [CoworkShellMode] {
        [.missionControl, .home, .projects, .goals, .tasks, .memory]
    }
    public static var advancedCases: [CoworkShellMode] {
        [.workflows, .analytics, .sessions, .teams, .assistants, .tools, .schedule, .agents, .research, .director, .factory]
    }

    public var label: String {
        switch self {
        case .missionControl: return L10n.keepOSMissionControl
        case .home: return L10n.keepAsk
        case .projects: return L10n.keepOSProjects
        case .goals: return L10n.keepOSGoals
        case .tasks: return L10n.keepOSTasks
        case .memory: return L10n.keepOSMemory
        case .workflows: return L10n.keepOSWorkflows
        case .analytics: return L10n.keepOSAnalytics
        case .sessions: return L10n.coworkSessions
        case .teams: return L10n.coworkTeams
        case .assistants: return L10n.coworkAssistants
        case .tools: return L10n.coworkTools
        case .schedule: return L10n.coworkSchedule
        case .agents: return L10n.coworkAgents
        case .research: return L10n.keepOSResearch
        case .director: return L10n.keepOSDirector
        case .factory: return L10n.keepOSFactory
        }
    }

    public var systemImage: String {
        switch self {
        case .missionControl: return "gauge.with.dots.needle.67percent"
        case .home: return "text.bubble.fill"
        case .projects: return "folder.fill"
        case .goals: return "target"
        case .tasks: return "checklist"
        case .memory: return "brain.head.profile"
        case .workflows: return "arrow.triangle.branch"
        case .analytics: return "chart.xyaxis.line"
        case .sessions: return "bubble.left.and.bubble.right.fill"
        case .teams: return "person.3.fill"
        case .assistants: return "person.2.fill"
        case .tools: return "wrench.and.screwdriver.fill"
        case .schedule: return "calendar.badge.clock"
        case .agents: return "cpu.fill"
        case .research: return "magnifyingglass"
        case .director: return "film"
        case .factory: return "hammer.fill"
        }
    }

    public var isAdvanced: Bool { Self.advancedCases.contains(self) }
}
