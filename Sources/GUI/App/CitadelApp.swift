import SwiftUI
import AppKit

@main
struct CitadelApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(delegate.state)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    let cowork = CoworkState()
    let keepOS = KeepOSState()
    let forge = ForgeState()
    let fortress = FortressViewModel()
    let shellRouter = CitadelShellRouter()
    var menubar: MenubarController!
    var windowManager: WindowManager!
    var systemExtension: SystemExtensionManager!

    nonisolated override init() { super.init() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        fortress.bind(appState: state)
        windowManager = WindowManager(state: state, cowork: cowork, keepOS: keepOS, forge: forge, fortress: fortress, router: shellRouter)
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }
        menubar = MenubarController(state: state, windows: windowManager, cowork: cowork)
        menubar.install()
        keepOS.bind(cowork: cowork, appState: state)
        state.helper.registerDaemon()
        state.helper.connect()
        state.syncSharedRules()

        systemExtension = SystemExtensionManager(state: state)
        if ProcessInfo.processInfo.environment["CITADEL_DEMO"] == "1"
            || ProcessInfo.processInfo.environment["CITADEL_FORTRESS_DEMO"] == "1" {
            fortress.loadDemo()
            state.loadDemoData()
        } else {
            systemExtension.activate()
            fortress.startEngine()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.windowManager.showMainWindow()
            CitadelDeskCompanionController.shared.onRequestMainWindow = { [weak self] in
                self?.windowManager.showMainWindow()
            }
            CitadelDeskCompanionController.shared.presentIfNeeded()
        }

        Task { await CitadelUpdateController.shared.checkIfNeeded() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.purgeSessionRulesOnQuit()
        Task { @MainActor in
            await forge.shutdown()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        windowManager.showMainWindow()
        return true
    }
}
