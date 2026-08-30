import AppKit
import Trackpads

/// The status item: the way into the window, and until Tap Tuning can say it, what the app is
/// making of the glass.
/// The readout is scaffolding and goes when that page arrives.
/// It shows what `DebugSummary` counted rather than asking the log.
@MainActor
final class StatusItem: NSObject, NSMenuDelegate {
    private let listening: Listening
    /// Nil in a release build, and then the menu shows no readout at all.
    private let summary: DebugSummary?
    private let showSettings: @MainActor () -> Void

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(
        listening: Listening,
        summary: DebugSummary?,
        showSettings: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.summary = summary
        self.showSettings = showSettings
        super.init()

        item.button?.image = NSImage(
            systemSymbolName: "hand.tap",
            // The product name, which VoiceOver speaks; not localised, since it is only the name.
            accessibilityDescription: Bundle.main.name
        )
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Read fresh on every open: a trackpad unplugged, switched off or closed in a lid leaves
        // the registry.
        let attached = Trackpad.all()

        menu.removeAllItems()
        // Named as macOS names it; there is only one settings window and this opens it.
        menu.addItem(
            withTitle: String(localized: "Settings…", comment: "Status-bar menu item that opens the settings window."),
            action: #selector(openSettings),
            keyEquivalent: ","
        ).target = self

        // The state line, the last gesture and the trackpad list are debug readout, not product
        // copy:
        // deleted when Tap Tuning can show it, so none is localised.
        if let lines = summary?.lines(listening: listening, attached: attached) {
            menu.addItem(.separator())
            menu.addItem(withTitle: lines.state, action: nil, keyEquivalent: "")
            if let lastGesture = lines.lastGesture {
                menu.addItem(withTitle: lastGesture, action: nil, keyEquivalent: "")
            }

            menu.addItem(.separator())
            for trackpad in lines.trackpads {
                menu.addItem(withTitle: trackpad, action: nil, keyEquivalent: "")
            }
        }

        // Only while the app is on: offering the permission pane for an off app would diagnose a
        // grant that is not the problem.
        if listening.isOn, !listening.isListening {
            menu.addItem(.separator())
            menu.addItem(
                withTitle: String(
                    localized: "Open Input Monitoring Settings…",
                    comment: "Status-bar menu item that opens System Settings to the Input Monitoring pane."
                ),
                action: #selector(openInputMonitoringSettings),
                keyEquivalent: ""
            ).target = self
        }

        menu.addItem(.separator())
        menu.addItem(
            withTitle: String(localized: "Quit", comment: "Status-bar menu item that quits the app."),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
    }

    @objc private func openSettings() {
        showSettings()
    }

    @objc private func openInputMonitoringSettings() {
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        NSWorkspace.shared.open(URL(string: pane)!)
    }
}
