import SwiftUI

public enum ForgeShellMode: String, CaseIterable, Identifiable, Sendable {
    case studio
    case auteur
    case edit
    case library
    case queue
    case models

    public var id: String { rawValue }

    public static var primaryCases: [ForgeShellMode] {
        [.studio, .auteur, .edit, .library]
    }

    public static var secondaryCases: [ForgeShellMode] {
        [.queue, .models]
    }

    public var isSecondary: Bool { Self.secondaryCases.contains(self) }

    public var label: String {
        switch self {
        case .studio: return L10n.forgeStudio
        case .auteur: return L10n.forgeAuteur
        case .edit: return L10n.forgeEdit
        case .library: return L10n.forgeLibrary
        case .queue: return L10n.forgeQueue
        case .models: return L10n.forgeModels
        }
    }

    public var systemImage: String {
        switch self {
        case .studio: return "paintbrush.pointed.fill"
        case .auteur: return "film.stack.fill"
        case .edit: return "slider.horizontal.3"
        case .library: return "square.grid.2x2.fill"
        case .queue: return "list.bullet.rectangle.fill"
        case .models: return "cube.fill"
        }
    }
}
