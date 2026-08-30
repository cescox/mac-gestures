import AppKit

/// What AppKit still has to be told, in a SwiftUI app: the activation policy, when to build the app
/// and when to start it, and what a reopen means. A SwiftUI `App` has no launch hooks, and the
/// parts must be built before anything reads them; `Assembly` holds that order and this says when.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Built on first use, which `applicationWillFinishLaunching` forces.
    lazy var assembly = Assembly()

    /// Held for the life of the process: a status item nobody holds is one AppKit forgets.
    private var statusItem: StatusItem?

    /// `LSUIElement` already makes this an accessory app; set here so the policy holds however the
    /// binary starts. The window raises it to `.regular` while it is open.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        MainMenu.install()
        statusItem = StatusItem(
            listening: assembly.listening,
            inputMonitoring: assembly.inputMonitoring,
            settingsStore: assembly.settingsStore,
            recording: assembly.recording,
            summary: assembly.summary,
            showSettings: { [assembly] in assembly.showSettings() },
            allowInputMonitoring: { [assembly] in assembly.allow() }
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        assembly.start()
    }

    /// Opening the app while it is running shows the window. For an accessory app with no window,
    /// AppKit would do nothing, and a person who went looking for the app deserves better. Distinct
    /// from a cold launch, which answers with the status item alone. `hasVisibleWindows` is not
    /// consulted: open, the window comes forward; closed, it is built.
    func applicationShouldHandleReopen(_ application: NSApplication, hasVisibleWindows: Bool) -> Bool {
        assembly.showSettings()
        return true
    }
}
