import AppKit
import ContactSource
import Frames
import Recogniser

/// The app's only visible surface: a status item saying whether contacts are arriving, with the
/// Input Monitoring pane one click away when they are not.
@MainActor
final class MenuBar: NSObject, NSMenuDelegate {
    /// Set immediately after construction: this object, the source and `Listening` form a cycle
    /// that this closes.
    var listening: Listening?

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var frames = 0
    private var trackpads: Set<TrackpadNumber> = []
    private var lastGesture: Gesture?

    override init() {
        super.init()

        statusItem.button?.image = NSImage(
            systemSymbolName: "hand.tap",
            accessibilityDescription: Bundle.main.name
        )
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func record(_ frame: Frame) {
        frames += 1
        trackpads.insert(frame.trackpad)
    }

    /// Only a gesture shows here: a tap or a refusal is a step towards one, and the log holds
    /// those.
    func record(_ recognition: Recognition) {
        if case let .gesture(gesture) = recognition { lastGesture = gesture }
    }

    func record(_ notice: Notice) {
        if case .trackpadsForgotten = notice { trackpads.removeAll() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // A permission granted since the last look shows at once, not after the retry interval.
        listening?.attempt()

        let attached = Trackpad.all()

        menu.removeAllItems()
        menu.addItem(withTitle: state(outOf: attached.count), action: nil, keyEquivalent: "")
        if let lastGesture {
            menu.addItem(
                withTitle: "Last gesture: \(lastGesture)",
                action: nil,
                keyEquivalent: ""
            )
        }

        menu.addItem(.separator())
        for trackpad in attached {
            let transport = trackpad.transport.map { " — \($0)" } ?? ""
            menu.addItem(withTitle: "\(trackpad.name ?? "Trackpad")\(transport)", action: nil, keyEquivalent: "")
        }

        if !isListening {
            menu.addItem(.separator())
            menu.addItem(
                withTitle: "Open Input Monitoring Settings…",
                action: #selector(openInputMonitoringSettings),
                keyEquivalent: ""
            ).target = self
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private var isListening: Bool { listening?.isListening ?? false }

    /// The menu's top line. Two counts from sources that cannot be joined, shown together because
    /// either alone misleads: attached says nothing of arrival, and contacts reset on a departure.
    private func state(outOf attached: Int) -> String {
        guard isListening else { return "Not receiving contacts" }
        guard frames > 0 else { return "No contacts yet" }
        return "\(frames) frames from \(trackpads.count) of \(attached) trackpad\(attached == 1 ? "" : "s")"
    }

    @objc private func openInputMonitoringSettings() {
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        NSWorkspace.shared.open(URL(string: pane)!)
    }
}
