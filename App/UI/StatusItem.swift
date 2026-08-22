import AppKit
import Frames
import Recogniser
import TrackpadMonitor
import TrackpadSensor

/// The status item: the way into the window, and until Tap Tuning can say it, what the app is
/// making of the glass.
/// The readout is scaffolding and goes when that page arrives.
/// It counts what arrives rather than asking the log.
@MainActor
final class StatusItem: NSObject, NSMenuDelegate {
    private let listening: Listening
    /// App-level infrastructure, handed to the window unchanged: its lifetime is the app's, not any
    /// one window's.
    private let trackpadMonitor: TrackpadMonitor
    /// The settings window while it is open, nothing between times. Built on first ask, since most
    /// launches never open it; dropped on close so the next ask starts fresh.
    private var settings: Window?

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    /// The readout's counters. `frames` counts for the life of the process and is never reset, so
    /// it reads as a total.
    private var frames = 0
    private var trackpads: Set<TrackpadNumber> = []
    private var lastGesture: Gesture?

    init(listening: Listening, trackpadMonitor: TrackpadMonitor) {
        self.listening = listening
        self.trackpadMonitor = trackpadMonitor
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

    func record(_ frame: Frame) {
        frames += 1
        trackpads.insert(frame.trackpad)
    }

    /// Only a gesture shows here: a tap or a refusal is a step towards one, and the log holds
    /// those.
    func record(_ recognition: Recognition) {
        if case let .gesture(gesture) = recognition.outcome { lastGesture = gesture }
    }

    func record(_ notice: Notice) {
        // The sensor has dropped these numbers and never reissues one.
        if case .trackpadsForgotten = notice { trackpads.removeAll() }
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
        menu.addItem(.separator())
        menu.addItem(withTitle: state(outOf: attached.count), action: nil, keyEquivalent: "")
        if let lastGesture {
            menu.addItem(withTitle: "Last gesture: \(lastGesture)", action: nil, keyEquivalent: "")
        }

        menu.addItem(.separator())
        for trackpad in attached {
            let transport = trackpad.transport.map { " — \($0)" } ?? ""
            menu.addItem(withTitle: "\(trackpad.name ?? "Trackpad")\(transport)", action: nil, keyEquivalent: "")
        }

        // Only while the app is on: offering the permission pane for an off app would diagnose a
        // grant that is not the problem.
        if isOn, !isListening {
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

    private var isListening: Bool { listening.isListening }
    private var isOn: Bool { listening.isOn }

    /// The menu's top line. Two counts from sources that cannot be joined, shown together because
    /// either alone misleads: attached says nothing of arrival, and contacts reset on a departure.
    private func state(outOf attached: Int) -> String {
        // First: switched off, the app is not listening on purpose, and reporting a fault would
        // send someone looking for one.
        guard isOn else { return "Off" }
        guard isListening else { return "Not receiving contacts" }
        guard frames > 0 else { return "No contacts yet" }
        return "\(frames) frames from \(trackpads.count) of \(attached) trackpad\(attached == 1 ? "" : "s")"
    }

    @objc private func openSettings() {
        if settings == nil {
            settings = Window(listening: listening, trackpadMonitor: trackpadMonitor, whenClosed: { [weak self] in
                self?.settings = nil
                // Back to the resting policy: the Dock icon belongs to the window, not the app.
                NSApp.setActivationPolicy(.accessory)
            })
        }

        // A foreground app while the window is up: an accessory app never owns the menu bar, so ⌘C
        // and ⌘V have nowhere to come from.
        NSApp.setActivationPolicy(.regular)

        settings?.show()
    }

    @objc private func openInputMonitoringSettings() {
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        NSWorkspace.shared.open(URL(string: pane)!)
    }
}
