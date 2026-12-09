import AppKit

/// The menu the status item opens: what the app is doing and its switch, the way into the window
/// and out of the app, and the first place a person is told something is wrong. It is an `NSMenu`
/// itself, so it can be its own delegate and be handed straight to the status item. It reads
/// top to bottom as state, remedy, then the ways out.
@MainActor
final class StatusMenu: NSMenu, NSMenuDelegate {
    private let listening: Listening
    private let permission: Permission
    private let updates: Updates
    /// Debug builds only; nil in a release build.
    private let debugTools: DebugTools?
    /// What Settings… does, as a closure so what this type decides is testable without a window.
    private let showWindow: @MainActor () -> Void

    /// The menu's first row, the one item that outlives a rewrite. Held, not rebuilt: a switch
    /// replaced under a finger misses the click, and `removeAllItems` only detaches an item.
    private let headerItem = NSMenuItem()

    init(
        listening: Listening,
        permission: Permission,
        settingsStore: SettingsStore,
        updates: Updates,
        debugTools: DebugTools?,
        showWindow: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.permission = permission
        self.updates = updates
        self.debugTools = debugTools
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
            await permission.readAgain()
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
            standing.isEnabled = fresh.isEnabled
        }
    }

    private func lines() -> [NSMenuItem] {
        // First: the only line in a release build that says whether the app is watching.
        var items = [headerItem]

        // What to do about the state line's trouble; read from the same state as the icon's badge.
        if listening.state == .permissionMissing {
            items.append(.separator())
            let remedy = NSMenuItem(
                title: Permission.remedy, action: #selector(allow), keyEquivalent: "")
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
        items += updateLines()

        // Below the product and above Quit, so the scaffolding is a block on its own.
        items += debugLines(of: debugTools, state: listening.state)

        // The version's only place: with no Dock icon the app has no app menu to hold About.
        items.append(.separator())
        let about = NSMenuItem(
            title: String(
                localized: "About \(Bundle.main.name)",
                comment: "Status-bar menu item that opens macOS's standard About window, with the app's icon, name and version. %@ is the app's name."),
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        about.target = self
        items.append(about)
        items.append(NSMenuItem(
            title: String(
                localized: "Quit \(Bundle.main.name)",
                comment: "Status-bar menu item that quits the app. %@ is the app's name."),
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

    /// Beside Settings, where macOS puts Check for Updates in an app menu. An app that cannot be
    /// updated where it is says how to fix it.
    private func updateLines() -> [NSMenuItem] {
        let check = NSMenuItem(
            title: String(
                localized: "Check for Updates…",
                comment: "Status-bar menu item that checks for a new version of the app now."),
            action: #selector(checkForUpdates),
            keyEquivalent: "")
        check.target = self
        check.isEnabled = updates.canCheck
        var items = [check]

        if updates.needsMoving {
            items.append(NSMenuItem(
                title: String(
                    localized: "Move \(Bundle.main.name) to Applications to update it",
                    comment: """
                        Status-bar menu line under Check for Updates while the app runs from where it \
                        was downloaded, or from a disk image, where no update can replace it. %@ is \
                        the app's name.
                        """),
                action: nil, keyEquivalent: ""))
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

    /// The selector's name is the menu item's accessibility identifier, which `AppTests/UI` finds
    /// it by: renaming this renames that.
    @objc private func openSettings() {
        showWindow()
    }

    /// The selector's name is the menu item's accessibility identifier, as `openSettings` says.
    @objc private func allow() {
        permission.ask()
    }

    @objc private func checkForUpdates() {
        updates.check()
    }

    /// In front first: an app with no Dock icon is not active while its menu is open.
    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }
}
