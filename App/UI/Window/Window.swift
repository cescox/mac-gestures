import AppKit
import Recognition
import Trackpads
import Recordings
import SwiftUI

/// The app's window, in the shape of System Settings: a fixed-width sidebar of pages and an
/// on/off switch in the titlebar. Built in AppKit because `NSSplitViewItem` is the only place a
/// sidebar's width is a width rather than a draggable preference that outlives the launch.
@MainActor
final class Window: NSWindowController {
    /// System Settings' own window, so this one lands where that one lands, on the macOS measured.
    private enum Measured {
        static let width: CGFloat = 723
        static let minimumHeight: CGFloat = 470
        /// Opens taller than a settings window because the pad is the hero.
        static let height: CGFloat = 640
        static let sidebarThickness: CGFloat = 215
        /// `NSSwitch.fittingSize` reports one size at every control size, so it cannot be asked;
        /// this is `.large`.
        static let switchSize = NSSize(width: 64, height: 28)
    }

    /// A gap so the switch does not sit against the window's edge; unlike `Measured`, a design
    /// choice.
    private static let switchInset: CGFloat = 12

    /// The frame is remembered across launches; the divider is not.
    private static let frameName = NSWindow.FrameAutosaveName("Window")

    private let listening: Listening
    private let permission: AccessibilityPermission
    private let settingsStore: SettingsStore
    /// Asked rather than held: a run can have more than one window.
    private let isPermissionSheetOwed: @MainActor () -> Bool
    private let whenPermissionSheetShown: @MainActor () -> Void
    private var permissionSheet: NSWindow?
    /// The titlebar's on/off switch, held so it can follow `isOn`: the status menu may have written
    /// it.
    private let onOffControl = NSSwitch()
    private let split: NSSplitViewController
    private let whenClosed: @MainActor () -> Void

    init(
        listening: Listening,
        permission: AccessibilityPermission,
        trackpadMonitor: TrackpadMonitor,
        reported: Reported,
        settingsStore: SettingsStore,
        boundActions: BoundActions,
        recording: Recording.Writer?,
        isPermissionSheetOwed: @escaping @MainActor () -> Bool,
        whenPermissionSheetShown: @escaping @MainActor () -> Void,
        whenClosed: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.permission = permission
        self.settingsStore = settingsStore
        self.isPermissionSheetOwed = isPermissionSheetOwed
        self.whenPermissionSheetShown = whenPermissionSheetShown
        self.whenClosed = whenClosed

        // Built before its content so a selection can retitle it. Held weakly below, or the window
        // would own a closure that owns it.
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Measured.width, height: Measured.height),
            // Lets the sidebar run up behind the traffic lights; otherwise it is an inset floating
            // panel.
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        // Said once: the sidebar rebuilds the detail pane on every selection, and two spellings of
        // the same collaborators would drift.
        let detail = { (page: Page) in
            DetailPane(
                page: page, trackpadMonitor: trackpadMonitor, reported: reported,
                listening: listening, permission: permission,
                settingsStore: settingsStore, boundActions: boundActions, recording: recording)
        }
        let content = NSHostingController(rootView: detail(.opening))
        let sidebar = NSHostingController(
            rootView: Sidebar(boundActions: boundActions, show: { [weak window] page in
                content.rootView = detail(page)
                content.view.setAccessibilityLabel(page.title)
                window?.title = page.title
            })
        )
        // Both, or a hosting controller's own preferred size outranks the window width and the
        // sidebar thickness set below.
        content.sizingOptions = []
        sidebar.sizingOptions = []
        // On the panes, not the SwiftUI inside them: VoiceOver lands on the split item's wrapper.
        sidebar.view.setAccessibilityLabel(Sidebar.name)
        content.view.setAccessibilityLabel(Page.opening.title)

        // The sidebar factory, never a plain item: that drops the sidebar below the titlebar and
        // its material goes flat grey.
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebar)
        sidebarItem.allowsFullHeightLayout = true
        sidebarItem.canCollapse = false
        sidebarItem.minimumThickness = Measured.sidebarThickness
        sidebarItem.maximumThickness = Measured.sidebarThickness

        // No `autosaveName`: an autosave restores one stray drag over the thickness set below.
        split = NSSplitViewController()
        split.addSplitViewItem(sidebarItem)

        split.addSplitViewItem(NSSplitViewItem(viewController: content))

        window.contentViewController = split
        window.title = Page.opening.title
        // Released on close, the window would be freed under a controller still holding it.
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        // Equal widths is how AppKit is told "vertical resize only".
        window.contentMinSize = NSSize(width: Measured.width, height: Measured.minimumHeight)
        window.contentMaxSize = NSSize(width: Measured.width, height: .greatestFiniteMagnitude)

        super.init(window: window)

        window.delegate = self

        let toolbar = NSToolbar(identifier: "Window")
        toolbar.delegate = self
        // The default reserves a label band, leaving the titlebar taller than System Settings'.
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar

        // The titlebar's height is macOS's to decide, and reads correctly only once the toolbar is
        // installed.
        let titlebar = window.frame.height - window.contentLayoutRect.height
        window.addTitlebarAccessoryViewController(onOff(centredIn: titlebar))
        followListening()

        // After the toolbar: sized before it, the window opens taller by the toolbar's height.
        window.setContentSize(NSSize(width: Measured.width, height: Measured.height))

        // Transparency is what removes the rule under the titlebar; `titlebarSeparatorStyle` does
        // not, on the window or on either split item.
        window.titlebarAppearsTransparent = true

        // Centred first, so a launch with nothing remembered does not open in the corner.
        window.center()
        shouldCascadeWindows = false
        window.setFrameAutosaveName(Self.frameName)
        window.setFrameUsingName(Self.frameName)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Raises the permission sheet, if this run still owes one.
    ///
    /// Marked shown when it goes up, not when dismissed: closing the window takes the sheet with
    /// it. Only while the missing permission is stopping something.
    private func presentThePermissionSheet() {
        guard permissionSheet == nil, isPermissionSheetOwed(), let window else { return }
        guard permission.isDenied(whileOn: listening) else { return }

        let host = NSHostingController(
            rootView: PermissionSheet(dismiss: { [weak self] in
                self?.endThePermissionSheet()
            })
        )
        // The sheet's own view carries the label: a hosting controller's view is what VoiceOver
        // lands on.
        host.view.setAccessibilityLabel(PermissionSheet.name)
        let sheet = NSWindow(contentViewController: host)
        permissionSheet = sheet
        whenPermissionSheetShown()
        window.beginSheet(sheet)
        watchForThePermissionSheetEnding()
    }

    /// Ends the sheet once the denial is gone. `withObservationTracking` reports one change, so it
    /// is armed again after each.
    private func watchForThePermissionSheetEnding() {
        withObservationTracking {
            _ = permission.isDenied(whileOn: listening)
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self, permissionSheet != nil else { return }
                if !permission.isDenied(whileOn: listening) {
                    endThePermissionSheet()
                } else {
                    watchForThePermissionSheetEnding()
                }
            }
        }
    }

    private func endThePermissionSheet() {
        guard let permissionSheet else { return }
        window?.endSheet(permissionSheet)
        self.permissionSheet = nil
    }

    /// Opens the window and brings it forward. Uses `ignoringOtherApps:` because
    /// `NSApp.activate()` can leave it unfocused; it is not deprecated in any shipping release, and
    /// `NSRunningApplication`'s equivalent has no effect. Nothing else may open the system's
    /// permission dialog at launch: this window would come up in front of it.
    func show() {
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        presentThePermissionSheet()
    }

    /// The on/off control, as a titlebar accessory: a toolbar item wraps a custom view in a bezel
    /// and stretches it, drawing `.large` smaller than `.regular`.
    private func onOff(centredIn titlebar: CGFloat) -> NSTitlebarAccessoryViewController {
        onOffControl.controlSize = .large
        onOffControl.target = self
        onOffControl.action = #selector(toggle)
        // The name alone, as `StatusHeader`'s switch has it: only the name, so nothing to
        // translate.
        onOffControl.setAccessibilityLabel(Bundle.main.name)
        // Frames, not constraints: Auto Layout puts the accessory at the window's corner, and a
        // container only as tall as the switch drops it to the row's bottom.
        onOffControl.frame = NSRect(
            origin: NSPoint(x: 0, y: (titlebar - Measured.switchSize.height) / 2),
            size: Measured.switchSize
        )

        let container = NSView(frame: NSRect(
            x: 0,
            y: 0,
            width: Measured.switchSize.width + Self.switchInset,
            height: titlebar
        ))
        container.addSubview(onOffControl)

        let accessory = NSTitlebarAccessoryViewController()
        accessory.layoutAttribute = .trailing
        accessory.view = container
        return accessory
    }

    /// Moves the titlebar switch to what `isOn` says, and keeps moving it.
    ///
    /// Mandatory: the status menu carries a switch too, and this window stays open to show a stale
    /// one. `withObservationTracking` reports one change, so it is armed again on the next turn.
    private func followListening() {
        withObservationTracking {
            onOffControl.state = listening.isOn ? .on : .off
        } onChange: {
            Task { @MainActor [weak self] in self?.followListening() }
        }
    }

    /// Writes the store and nothing else: `SettingsStore` owns what "on" means, so this switch and
    /// the status menu's agree.
    @objc private func toggle(_ sender: NSSwitch) {
        settingsStore.settings.isOn = sender.state == .on
    }
}

extension Window: NSWindowDelegate {
    /// A close ends this object. The owner is told on the next run-loop turn: inline would free the
    /// window while AppKit is still inside the close.
    func windowWillClose(_ notification: Notification) {
        DispatchQueue.main.async { [whenClosed] in whenClosed() }
    }
}

extension Window: NSToolbarDelegate {
    /// The toolbar's one item: the separator that keeps the titlebar's divider over the sidebar's.
    /// It tracks the split view, so sidebar animation cannot push a trailing item into overflow.
    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard identifier == .trackingSeparator else { return nil }
        return NSTrackingSeparatorToolbarItem(
            identifier: identifier,
            splitView: split.splitView,
            dividerIndex: 0
        )
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.trackingSeparator]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.trackingSeparator]
    }
}

private extension NSToolbarItem.Identifier {
    static let trackingSeparator = NSToolbarItem.Identifier("trackingSeparator")
}
