import AppKit
import Recognition
import Recordings
import Trackpads

/// The menu the status item opens: what the app is doing and its switch, the way into the window
/// and out of the app, and the first place a person is told something is wrong. It is an `NSMenu`
/// itself, so it can be its own delegate and be handed straight to the status item. It reads
/// top to bottom as state, remedy, then the ways out.
@MainActor
final class StatusMenu: NSMenu, NSMenuDelegate {
    private let listening: Listening
    private let permission: AccessibilityPermission
    /// Nil in a release build, exactly as the summary is.
    private let recording: Recording.Writer?
    /// Debug builds only; nil in a release build.
    private let summary: DebugSummary?
    /// What Settings… does, as a closure so what this type decides is testable without a window.
    private let showWindow: @MainActor () -> Void

    /// The menu's first row, the one item that outlives a rewrite. Held, not rebuilt: a switch
    /// replaced under a finger misses the click, and `removeAllItems` only detaches an item.
    private let headerItem = NSMenuItem()

    init(
        listening: Listening,
        permission: AccessibilityPermission,
        settingsStore: SettingsStore,
        recording: Recording.Writer?,
        summary: DebugSummary?,
        showWindow: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.permission = permission
        self.recording = recording
        self.summary = summary
        self.showWindow = showWindow
        super.init(title: "")

        headerItem.view = StatusMenuHeader(listening: listening, settingsStore: settingsStore)
        delegate = self
        // Enabled state is written with the items: AppKit validates only as the menu opens, and
        // this menu is written again while open.
        autoenablesItems = false
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("StatusMenu is built in code, never from a nib.") }

    func menuNeedsUpdate(_ menu: NSMenu) {
        write(menu)
        Task {
            let known = permission.isAllowed
            await permission.askAgain()
            if permission.isAllowed != known { write(menu) }
        }
    }

    /// Brings the menu up to what is true now: moves words onto the items already there while the
    /// lines stay the same, and rebuilds only when a line arrives or leaves. Keeping the items is
    /// the point: macOS reads the menu often while it is open, and refilling it each time hands
    /// back a different `Settings…`, so a click already on its way lands on an item in no menu.
    private func write(_ menu: NSMenu) {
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

        // What to do about the state line's trouble; read from the same state as the icon's badge.
        if listening.state == .permissionMissing {
            items.append(.separator())
            let remedy = NSMenuItem(
                title: AccessibilityPermission.remedy, action: #selector(allow), keyEquivalent: "")
            remedy.target = self
            items.append(remedy)
        }

        // Named as macOS names it; the window's own page is General because Settings… names the
        // window.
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
    /// only; a release shows neither the heading nor anything under it. Nothing here is localised.
    /// The mark is offered only while a recording is running: with nothing being kept it would be a
    /// button that quietly did nothing.
    private func debugLines() -> [NSMenuItem] {
        let marking = recording?.isOn == true
        guard summary != nil || marking else { return [] }

        var items: [NSMenuItem] = [.separator(), .sectionHeader(title: "Debug")]
        if let summary {
            // The registry read fresh on every opening: an unplugged or lid-closed trackpad leaves
            // it.
            let lines = summary.lines(state: listening.state, attached: Trackpad.all())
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
            // The key in the title is the global one `Assembly` installs, not a key equivalent of
            // this item, which would work only while the menu is open.
            let mark = NSMenuItem(
                title: "Mark This in the Recording  (or tap ⌃⇧)", action: #selector(self.mark), keyEquivalent: "")
            mark.target = self
            items.append(mark)
        }
        return items
    }


    /// The selector's name is the menu item's accessibility identifier, which `AppTests/UI` finds
    /// it by: renaming this renames that.
    @objc private func openSettings() {
        showWindow()
    }

    /// The selector's name is the menu item's accessibility identifier, as `openSettings` says.
    @objc private func allow() {
        permission.request()
    }

    @objc private func mark() {
        recording?.mark()
    }
}
