import SwiftUI

public enum PrismButtonKind: Sendable {
    /// Cursor + hover only — for nav pills and custom-chrome labels.
    case plain
    /// Outlined chip. Use for secondary actions (Cancel, New Task, Open…).
    case secondary
    /// Filled accent chip. Use for the one next action (Generate Plan, Run, Create).
    case primary
    /// Smaller outlined chip for dense cards.
    case compact
}

#if os(macOS)
import AppKit

private struct PrismClickableModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .contentShape(Rectangle())
                .pointerStyle(.link)
                .onHover { inside in
                    if inside {
                        NSCursor.pointingHand.set()
                    } else {
                        NSCursor.arrow.set()
                    }
                }
        } else {
            content
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        NSCursor.pointingHand.set()
                    } else {
                        NSCursor.arrow.set()
                    }
                }
        }
    }
}

public extension View {
    /// Hand cursor on hover (macOS). Apply to every tappable control including `Button`.
    func prismClickable() -> some View {
        modifier(PrismClickableModifier())
    }

    /// Hand cursor on segmented pickers and similar controls.
    func prismSegmentedControl() -> some View {
        prismClickable()
    }

    /// Default Prism interaction affordances for shell roots (buttons only).
    /// Toggles opt in via `PrismHandToggleStyle` at each call site to avoid recursive styling.
    func prismGlobalInteraction() -> some View {
        buttonStyle(PrismHandButtonStyle())
    }
}

public struct PrismHandButtonStyle: ButtonStyle {
    var kind: PrismButtonKind

    public init(kind: PrismButtonKind = .plain) {
        self.kind = kind
    }

    public func makeBody(configuration: Configuration) -> some View {
        PrismHandButtonBody(kind: kind, configuration: configuration)
    }
}

private struct PrismHandButtonBody: View {
    let kind: PrismButtonKind
    let configuration: ButtonStyleConfiguration
    @State private var hovering = false

    var body: some View {
        Group {
            if kind == .plain {
                configuration.label
                    .opacity(configuration.isPressed ? 0.86 : 1)
                    .brightness(hovering ? 0.08 : 0)
                    .onHover { hovering = $0 }
                    .prismClickable()
            } else {
                configuration.label
                    .font(font)
                    .foregroundStyle(foreground)
                    .padding(.horizontal, horizontalPadding)
                    .padding(.vertical, verticalPadding)
                    .background { chromeFill }
                    .overlay { chromeStroke }
                    .clipShape(shape)
                    .opacity(configuration.isPressed ? 0.86 : 1)
                    .scaleEffect(configuration.isPressed ? 0.98 : 1)
                    .onHover { hovering = $0 }
                    .prismClickable()
            }
        }
    }

    private var font: Font {
        kind == .compact ? .ps(10, weight: .semibold) : .ps(12, weight: .semibold)
    }

    private var foreground: Color {
        kind == .primary ? .white : PrismTheme.textPrimary
    }

    private var horizontalPadding: CGFloat {
        switch kind {
        case .plain: return 0
        case .compact: return 8
        case .secondary, .primary: return 12
        }
    }

    private var verticalPadding: CGFloat {
        switch kind {
        case .plain: return 0
        case .compact: return 5
        case .secondary, .primary: return 7
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: kind == .compact ? 7 : 9, style: .continuous)
    }

    @ViewBuilder
    private var chromeFill: some View {
        switch kind {
        case .plain:
            Color.clear
        case .secondary, .compact:
            shape.fill(PrismTheme.surfaceMuted.opacity(hovering ? 0.72 : 0.5))
        case .primary:
            shape.fill(PrismTheme.accent.opacity(hovering ? 1 : 0.92))
        }
    }

    @ViewBuilder
    private var chromeStroke: some View {
        switch kind {
        case .plain:
            EmptyView()
        case .secondary, .compact:
            shape.strokeBorder(PrismTheme.borderSubtle.opacity(hovering ? 0.9 : 0.55), lineWidth: 1)
        case .primary:
            shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        }
    }
}

public extension View {
    func prismButton(_ kind: PrismButtonKind = .secondary) -> some View {
        buttonStyle(PrismHandButtonStyle(kind: kind))
    }
}

/// Plain / borderless controls with hand cursor (replaces `.buttonStyle(.plain)`).
public struct PrismPlainHandButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.88 : 1)
            .prismClickable()
    }
}

/// Toggle style that preserves native checkbox/switch chrome but shows a hand cursor.
public struct PrismHandToggleStyle: ToggleStyle {
    public enum Kind {
        case automatic
        case checkbox
        case `switch`
    }

    private let kind: Kind

    public init(kind: Kind = .automatic) {
        self.kind = kind
    }

    @ViewBuilder
    public func makeBody(configuration: Configuration) -> some View {
        switch kind {
        case .automatic, .checkbox:
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
            .toggleStyle(.checkbox)
            .prismClickable()
        case .switch:
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
            .toggleStyle(.switch)
            .prismClickable()
        }
    }
}
#else
public extension View {
    func prismClickable() -> some View { self }
    func prismSegmentedControl() -> some View { self }
    func prismGlobalInteraction() -> some View { self }
    func prismButton(_ kind: PrismButtonKind = .secondary) -> some View {
        buttonStyle(PrismHandButtonStyle(kind: kind))
    }
}

public struct PrismHandButtonStyle: ButtonStyle {
    var kind: PrismButtonKind
    public init(kind: PrismButtonKind = .plain) { self.kind = kind }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.88 : 1)
    }
}

public struct PrismPlainHandButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.88 : 1)
    }
}

public struct PrismHandToggleStyle: ToggleStyle {
    public enum Kind { case automatic, checkbox, `switch` }
    private let kind: Kind
    public init(kind: Kind = .automatic) { self.kind = kind }
    public func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
    }
}
#endif
