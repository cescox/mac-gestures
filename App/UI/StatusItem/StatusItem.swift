import AppKit
import Recognition
import Recordings
import Trackpads

/// The menu bar item and the menu it opens: what the app is doing and its switch, the way into the
/// window and out of the app, and where a person is first told something is wrong.
/// The menu reads top to bottom as state, then trouble, then the ways out.
@MainActor
final class StatusItem: NSObject, NSMenuDelegate {
    private let listening: Listening
    private let inputMonitoring: InputMonitoring
    private let settingsStore: SettingsStore
    /// Nil in a release build, exactly as the summary is.
    private let recording: Recording.Writer?
    /// Debug builds only; nil in a release build.
    private let summary: DebugSummary?
    /// What Settings… and the remedy button do. Closures, as `Listening` takes `start` and `stop`,
    /// so what this type decides is testable without a window.
    private let showSettings: @MainActor () -> Void
    private let allowInputMonitoring: @MainActor () -> Void

    /// The menu's first row, held rather than rebuilt: a switch replaced under a finger misses the
    /// click.
    /// Held as the item too, since `removeAllItems` only detaches it.
    private let header: StatusHeader
    private let headerItem = NSMenuItem()

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(
        listening: Listening,
        inputMonitoring: InputMonitoring,
        settingsStore: SettingsStore,
        recording: Recording.Writer?,
        summary: DebugSummary?,
        showSettings: @escaping @MainActor () -> Void,
        allowInputMonitoring: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.inputMonitoring = inputMonitoring
        self.settingsStore = settingsStore
        self.recording = recording
        self.summary = summary
        self.showSettings = showSettings
        self.allowInputMonitoring = allowInputMonitoring
        // Writes the store and nothing else, as the titlebar's switch does.
        header = StatusHeader(listening: listening, inputMonitoring: inputMonitoring) { isOn in
            settingsStore.settings.isOn = isOn
        }
        super.init()

        headerItem.view = header

        let menu = NSMenu()
        menu.delegate = self
        // Enabled state is written with the items: AppKit validates only as the menu opens, and
        // this menu is written again while open.
        menu.autoenablesItems = false
        item.menu = menu

        watchTheSituation()
    }

    /// Redraws the icon whenever anything it reads changes.
    /// `withObservationTracking` reports one change and forgets, so it is re-armed after each, on
    /// the next turn since it reports before the value has moved.
    private func watchTheSituation() {
        withObservationTracking {
            // The mark and the words together: one without the other reports trouble to half its
            // readers.
            let image = Self.icon(for: situation)
            image.accessibilityDescription =
                Self.spoken(isOn: listening.isOn, denial: inputMonitoring.denial)
            item.button?.image = image
        } onChange: {
            Task { @MainActor [weak self] in self?.watchTheSituation() }
        }
    }

    /// What the icon says. Any denial outranks the switch: one revoked while running is kept until
    /// quit, so an icon reporting the switch would offer a fix that fails later.
    static func situation(isOn: Bool, denial: InputMonitoring.Denial?) -> Situation {
        guard denial == nil else { return .denied }
        return isOn ? .watching : .switchedOff
    }

    private var situation: Situation {
        Self.situation(isOn: listening.isOn, denial: inputMonitoring.denial)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        write(menu)
        // Started, not waited for: a menu may not stall on a child process. It opens with what was
        // last known and is written again if the answer moved.
        // Safe under an open menu only because `write` leaves unchanged items alone; macOS asks
        // constantly while a menu is open.
        Task {
            let known = inputMonitoring.isGranted
            await inputMonitoring.askAgain()
            if inputMonitoring.isGranted != known { write(menu) }
        }
    }

    /// Brings the menu up to what is true now, moving words onto the existing items while the lines
    /// stay.
    /// Keeping the items is the point: macOS reads the menu often while open, and refilling it
    /// makes a click already on its way land on an item in no menu.
    private func write(_ menu: NSMenu) {
        // Whatever else happens, the switch shows what is true now; it is held across a rebuild.
        header.refresh()

        let wanted = lines()
        guard Self.shape(of: menu.items) == Self.shape(of: wanted) else {
            menu.removeAllItems()
            for item in wanted { menu.addItem(item) }
            return
        }
        // The header is the same object in both and has no title of its own.
        for (standing, fresh) in zip(menu.items, wanted) where standing !== fresh {
            standing.title = fresh.title
        }
    }

    private func lines() -> [NSMenuItem] {
        // First: the only line in a release build that says whether the app is watching.
        var items = [headerItem]

        // Directly under the state line, as its explanation. `Denial` gates on the permission,
        // never the tap.
        // Asked whatever the switch says: the icon's mark promises this menu explains it.
        if let denial = inputMonitoring.denial {
            items.append(.separator())
            items.append(NSMenuItem(title: denial.words, action: nil, keyEquivalent: ""))
            let remedy = NSMenuItem(
                title: InputMonitoring.remedy, action: #selector(allow), keyEquivalent: "")
            // The denial's detail is the window's: a menu is glanced at, and the banner has the
            // width for it.
            remedy.target = self
            items.append(remedy)
        }

        // Named as macOS names it; there is only one settings window and this opens it.
        items.append(.separator())
        let settings = NSMenuItem(
            title: String(
                localized: "Settings…",
                comment: "Status-bar menu item that opens the settings window."),
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settings.target = self
        items.append(settings)

        // Below the product and above Quit, so the scaffolding is a block on its own.
        items += debugLines()

        items.append(.separator())
        items.append(NSMenuItem(
            title: String(localized: "Quit", comment: "Status-bar menu item that quits the app."),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        // An item with nothing to do reads as information. One carrying a view enables its own
        // controls; disabling it here would switch off the menu's one working control.
        for item in items where item.action == nil && item.view == nil {
            item.isEnabled = false
        }
        return items
    }

    /// What a menu reads as, less the words: whether it can be updated in place or must be rebuilt.
    private static func shape(of items: [NSMenuItem]) -> [Line] {
        items.map {
            Line(
                isSeparator: $0.isSeparatorItem,
                carriesAView: $0.view != nil,
                action: $0.action,
                key: $0.keyEquivalent
            )
        }
    }

    /// One line of the menu as everything but what it says.
    private struct Line: Equatable {
        let isSeparator: Bool
        let carriesAView: Bool
        let action: Selector?
        let key: String
    }

    /// Everything in this menu that is scaffolding, under one heading that says so. Debug builds
    /// only; nothing here is localised.
    /// The mark is offered only while a recording runs: otherwise it would be a button that quietly
    /// did nothing.
    private func debugLines() -> [NSMenuItem] {
        let marking = recording?.isOn == true
        guard summary != nil || marking else { return [] }

        var items: [NSMenuItem] = [.separator(), .sectionHeader(title: "Debug")]
        if let summary {
            // The registry read fresh on every opening: an unplugged or lid-closed trackpad leaves
            // it.
            let lines = summary.lines(listening: listening, attached: Trackpad.all())
            items.append(NSMenuItem(title: lines.state, action: nil, keyEquivalent: ""))
            if let lastGesture = lines.lastGesture {
                items.append(NSMenuItem(title: lastGesture, action: nil, keyEquivalent: ""))
            }
            items.append(.separator())
            for trackpad in lines.trackpads {
                items.append(NSMenuItem(title: trackpad, action: nil, keyEquivalent: ""))
            }
        }
        if marking {
            let mark = NSMenuItem(
                title: "Mark This in the Recording", action: #selector(self.mark), keyEquivalent: "")
            mark.target = self
            items.append(mark)
        }
        return items
    }


    /// The selector's name is the menu item's accessibility identifier, which `AppTests/UI` finds
    /// it by: renaming this renames that.
    @objc private func openSettings() {
        showSettings()
    }

    /// The selector's name is the menu item's accessibility identifier, as `openSettings` says.
    @objc private func allow() {
        allowInputMonitoring()
    }

    @objc private func mark() {
        recording?.mark()
    }

    /// The three things the icon can say. Not private, so the rule can be pinned without a running
    /// status bar.
    enum Situation {
        case watching
        case switchedOff
        case denied
    }

    /// How faint the icon is drawn when the app is not watching.
    private static let fadedHand: CGFloat = 0.40

    /// How much of the icon's height the badge takes, and how far the cleared ring around it
    /// reaches past its edge.
    private static let badgeScale: CGFloat = 0.55
    private static let badgeClearance: CGFloat = 1

    /// How far the slash keeps inside the icon, how wide it is drawn, and how wide the channel
    /// cleared under it is. Fractions of the icon, so they hold at any size.
    private static let slashInset: CGFloat = 0.10
    private static let slashWidth: CGFloat = 0.09
    private static let slashClearance: CGFloat = 0.18

    /// The icon: a hand, faded when the app is not watching, under the mark that says why.
    /// Drawn at one size whatever it says, so it never grows as its mark appears. A template image.
    /// Not private, so these promises can be pinned without a running status bar.
    static func icon(for situation: Situation) -> NSImage {
        let hand = NSImage(systemSymbolName: "hand.tap", accessibilityDescription: nil)!
        let image = NSImage(size: hand.size, flipped: false) { rect in
            hand.draw(
                in: rect, from: .zero, operation: .sourceOver,
                fraction: situation == .watching ? 1 : Self.fadedHand)
            switch situation {
            case .watching: break
            case .switchedOff: Self.slash(in: rect)
            case .denied: Self.badge(in: rect)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// What the icon says to somebody who cannot see it: the name while the app is working, the
    /// name and the trouble while it is not.
    /// It takes the switch and the denial, not a `Situation`: the two denials mean opposite things,
    /// and `Denial.words` already says each.
    static func spoken(isOn: Bool, denial: InputMonitoring.Denial?) -> String {
        // The name alone, as `StatusHeader`'s switch has it: only the name, so nothing to
        // translate.
        let name = Bundle.main.name
        let trouble: String? =
            switch situation(isOn: isOn, denial: denial) {
            case .watching: nil
            case .switchedOff: StatusHeader.switchedOff
            case .denied: denial?.words
            }
        guard let trouble else { return name }
        return String(
            localized: "\(name), \(trouble)",
            comment: """
                The menu bar icon's spoken description while something is wrong: the app's name, \
                then what is wrong. Never drawn — it is what the mark on the icon says to somebody \
                who cannot see it.
                """
        )
    }

    /// Clears a channel through what is already drawn, then draws the mark into it.
    /// Mandatory, not decoration: a mark laid over the hand merges into it at menu bar size.
    private static func clearing(_ channel: () -> Void, then mark: () -> Void) {
        NSColor.black.set()
        NSGraphicsContext.current?.compositingOperation = .destinationOut
        channel()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        mark()
    }

    /// SF Symbols' exclamation mark, bottom-right over a cleared circle.
    private static func badge(in rect: NSRect) {
        let side = rect.height * Self.badgeScale
        let badge = NSRect(x: rect.maxX - side, y: rect.minY, width: side, height: side)
        Self.clearing {
            NSBezierPath(ovalIn: badge.insetBy(dx: -Self.badgeClearance, dy: -Self.badgeClearance))
                .fill()
        } then: {
            NSImage(systemSymbolName: "exclamationmark.circle.fill", accessibilityDescription: nil)!
                .draw(in: badge)
        }
    }

    /// A stroke from the bottom-left to the top-right corner. Drawn because SF Symbols has no
    /// slashed `hand.tap`; it runs against Apple's slashes so it crosses the pointing finger
    /// instead of hiding it.
    private static func slash(in rect: NSRect) {
        let path = NSBezierPath()
        path.move(to: NSPoint(
            x: rect.minX + rect.width * Self.slashInset,
            y: rect.minY + rect.height * Self.slashInset))
        path.line(to: NSPoint(
            x: rect.maxX - rect.width * Self.slashInset,
            y: rect.maxY - rect.height * Self.slashInset))
        path.lineCapStyle = .round
        Self.clearing {
            path.lineWidth = rect.height * Self.slashClearance
            path.stroke()
        } then: {
            path.lineWidth = rect.height * Self.slashWidth
            path.stroke()
        }
    }
}
