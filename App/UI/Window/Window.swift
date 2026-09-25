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
        /// A gesture page's fit with the permission bar showing, which a first launch always is.
        static let height: CGFloat = 708
        static let sidebarThickness: CGFloat = 215
    }

    // The objects every hosted view reads, put into the environment by `host(_:)`.
    private let listening: Listening
    private let permission: AccessibilityPermission
    private let trackpadMonitor: TrackpadMonitor
    private let reported: Reported
    private let settingsStore: SettingsStore
    private let boundActions: BoundActions
    private let systemGestures: SystemGestures
    private let recording: Recording.Writer?
    private let onOff: SwitchItem
    private let split: NSSplitViewController
    private let selection: Selection
    private let whenClosed: @MainActor () -> Void

    init(
        listening: Listening,
        permission: AccessibilityPermission,
        trackpadMonitor: TrackpadMonitor,
        reported: Reported,
        settingsStore: SettingsStore,
        boundActions: BoundActions,
        systemGestures: SystemGestures,
        recording: Recording.Writer?,
        whenClosed: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.permission = permission
        self.trackpadMonitor = trackpadMonitor
        self.reported = reported
        self.settingsStore = settingsStore
        self.boundActions = boundActions
        self.systemGestures = systemGestures
        self.recording = recording
        self.whenClosed = whenClosed
        self.selection = Selection()
        onOff = SwitchItem(OnOffSwitch(listening: listening, settingsStore: settingsStore))

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Measured.width, height: Measured.height),
            // Lets the sidebar run up behind the traffic lights; otherwise it is an inset floating
            // panel.
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        // No `autosaveName`: an autosave restores one stray drag over the thickness set below.
        split = NSSplitViewController()

        super.init(window: window)

        let content = host(DetailPane())
        let sidebar = host(Sidebar())
        // Or each controller's own preferred size outranks the window width and sidebar thickness.
        content.sizingOptions = []
        sidebar.sizingOptions = []
        // On the panes, not the SwiftUI inside them: VoiceOver lands on the split item's wrapper.
        sidebar.view.setAccessibilityLabel(Sidebar.name)

        // The sidebar factory, never a plain item: that drops the sidebar below the titlebar and
        // its material goes flat grey.
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebar)
        sidebarItem.allowsFullHeightLayout = true
        sidebarItem.canCollapse = false
        sidebarItem.minimumThickness = Measured.sidebarThickness
        sidebarItem.maximumThickness = Measured.sidebarThickness

        split.addSplitViewItem(sidebarItem)

        split.addSplitViewItem(NSSplitViewItem(viewController: content))

        window.contentViewController = split
        // Keeps Tab's order current as a page's controls come and go; SwiftUI does that only for a
        // window it is the content of.
        window.autorecalculatesKeyViewLoop = true
        // Released on close, the window would be freed under a controller still holding it.
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        // Equal widths is how AppKit is told "vertical resize only".
        window.contentMinSize = NSSize(width: Measured.width, height: Measured.minimumHeight)
        window.contentMaxSize = NSSize(width: Measured.width, height: .greatestFiniteMagnitude)
        // The width is fixed, so full screen would be this column with the display empty around it.
        window.collectionBehavior.insert(.fullScreenNone)

        window.delegate = self

        let toolbar = NSToolbar(identifier: "Window")
        toolbar.delegate = self
        // The default reserves a label band, leaving the titlebar taller than System Settings'.
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar

        onEveryChange(self) { [content] window in
            let title = window.selection.page.title
            window.window?.title = title
            content.view.setAccessibilityLabel(title)
        }

        // After the toolbar: sized before it, the window opens taller by the toolbar's height.
        window.setContentSize(NSSize(width: Measured.width, height: Measured.height))

        // The default, kept explicit: the titlebar's material blurs a page scrolling under it.
        window.titlebarAppearsTransparent = false

        shouldCascadeWindows = false
        WindowFrame.restore(window)
        onOff.settle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Hosts `view` with every object a hosted view reads in its environment, which a hosting
    /// controller does not inherit. Not `private`, so a sheet over the window is hosted here too.
    func host(_ view: some View) -> NSHostingController<some View> {
        NSHostingController(
            rootView: view
                .environment(selection)
                .environment(listening)
                .environment(permission)
                .environment(trackpadMonitor)
                .environment(reported)
                .environment(settingsStore)
                .environment(boundActions)
                .environment(systemGestures)
                .environment(\.recording, recording))
    }

    /// Opens the window and brings it forward, taking activation for the reason
    /// `takeTheForeground()` gives. Nothing else may open the system's permission dialog at launch:
    /// this window would come up in front of it.
    func show() {
        NSApp.setActivationPolicy(.regular)
        showWindow(nil)
        NSApp.takeTheForeground()
    }
}

extension Window: NSWindowDelegate {
    /// A close ends this object. Reported on the next run-loop turn, not inline, or it would be
    /// freed while AppKit is still inside the close. The app returns to its resting policy: the
    /// Dock icon belongs to the window.
    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        DispatchQueue.main.async { [whenClosed] in whenClosed() }
    }
}

extension Window: NSToolbarDelegate {
    /// The toolbar's two items: a separator that tracks the split view, and the on/off switch. The
    /// switch is a toolbar item so Tab reaches it; a titlebar accessory is never on the key view
    /// loop.
    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch identifier {
        case .trackingSeparator:
            return NSTrackingSeparatorToolbarItem(
                identifier: identifier,
                splitView: split.splitView,
                dividerIndex: 0
            )
        case .onOff:
            let item = NSToolbarItem(itemIdentifier: identifier)
            item.view = onOff
            // No capsule behind it: a toolbar item draws one, and a switch already is one.
            item.isBordered = false
            return item
        default:
            return nil
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.trackingSeparator, .flexibleSpace, .onOff]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.trackingSeparator, .flexibleSpace, .onOff]
    }
}

private extension NSToolbarItem.Identifier {
    static let trackingSeparator = NSToolbarItem.Identifier("trackingSeparator")
    static let onOff = NSToolbarItem.Identifier("onOff")
}

extension EnvironmentValues {
    /// The recording General offers, or nil in a release build. An entry of its own: it is not
    /// observable, so it cannot go in by type.
    @Entry var recording: Recording.Writer?
}
