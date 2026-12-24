import AppKit
import SwiftUI
import XCTest
@testable import Citadel

@MainActor
final class CitadelShellNavBarTests: XCTestCase {
    /// Tab names must all fit the narrowest window (1000 pt) at the largest text size, whatever the
    /// page and the language. A new tab or a longer name may break this.
    func testTabNamesFitTheNarrowestWindow() {
        let defaults = UserDefaults.standard
        let savedScale = AppFontScale.current
        let savedArguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        defer {
            AppFontScale.current = savedScale
            defaults.setVolatileDomain(savedArguments, forName: UserDefaults.argumentDomain)
        }

        AppFontScale.current = AppFontScale.maximum
        let title = width(of: Text("Citadel").font(.ps(22, weight: .bold, design: .rounded)))
        let room = 1000 - 2 * 20 - title - 16
        for locale in CitadelLocale.allCases {
            // Switches the language in memory only: the preferences on disk stay untouched.
            let arguments = savedArguments.merging(["citadel.locale": locale.rawValue]) { $1 }
            defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
            for page in Page.all {
                XCTAssertLessThanOrEqual(width(of: page.narrowestBar), room, "\(page.name), \(locale.rawValue)")
            }
        }
    }

    /// An unknown symbol name draws nothing, without any error.
    func testEveryTabHasAnIcon() {
        let icons = FortressShellMode.allCases.map(\.systemImage)
            + CoworkShellMode.allCases.map(\.systemImage)
            + ForgeShellMode.allCases.map(\.systemImage)
        for icon in icons {
            XCTAssertNotNil(NSImage(systemSymbolName: icon, accessibilityDescription: nil), icon)
        }
    }

    private func width(of view: some View) -> CGFloat {
        NSHostingView(rootView: view).fittingSize.width
    }

    private struct Page {
        let name: String
        let section: CitadelNavSection
        var fortress = FortressShellMode.activity
        var keep = CoworkShellMode.missionControl
        var forge = ForgeShellMode.studio

        static let all = FortressShellMode.allCases.map { Page(name: "Fortress \($0)", section: .fortress, fortress: $0) }
            + CoworkShellMode.allCases.map { Page(name: "Keep \($0)", section: .cowork, keep: $0) }
            + ForgeShellMode.allCases.map { Page(name: "Forge \($0)", section: .forge, forge: $0) }

        var narrowestBar: CitadelShellNavBar {
            CitadelShellNavBar(
                expandedSection: .constant(section),
                fortressMode: .constant(fortress),
                coworkMode: .constant(keep),
                forgeMode: .constant(forge),
                density: .namesOnly,
                onKeepHelp: section == .cowork ? {} : nil,
                onFortressHelp: section == .fortress ? {} : nil,
                onForgeHelp: section == .forge ? {} : nil
            )
        }
    }
}
