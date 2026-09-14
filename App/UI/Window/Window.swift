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
        static let height: CGFloat = 614
        static let sidebarThickness: CGFloat = 215
    }

    /// The frame is remembered across launches; the divider is not.
    private static let frameName = NSWindow.FrameAutosaveName("Window")

    private let listening: Listening
    private let permission: AccessibilityPermission
    private let settingsStore: SettingsStore
    /// Asked rather than held: a run can have more than one window.
    private let isPermissionSheetOwed: @MainActor () -> Bool
    private let whenPermissionSheetShown: @MainActor () -> Void
    /// The sheet while it is up. Dropping it ends the watch that took it down.
    private var permissionSheet: PermissionSheet.Raised?
    /// The on/off switch, held so it can follow `isOn`: the status menu may have written it.
    private let onOff = SwitchItem()
    private let split: NSSplitViewController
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
                settingsStore: settingsStore, boundActions: boundActions,
                systemGestures: systemGestures, recording: recording)
        }
        let content = NSHostingController(rootView: detail(.opening))
        let sidebar = NSHostingController(
            rootView: Sidebar(boundActions: boundActions, systemGestures: systemGestures, show: { [weak window] page in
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
        // Keeps Tab's order current as a page's controls come and go; SwiftUI does that only for a
        // window it is the content of.
        window.autorecalculatesKeyViewLoop = true
        window.title = Page.opening.title
        // Released on close, the window would be freed under a controller still holding it.
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        // Equal widths is how AppKit is told "vertical resize only".
        window.contentMinSize = NSSize(width: Measured.width, height: Measured.minimumHeight)
        window.contentMaxSize = NSSize(width: Measured.width, height: .greatestFiniteMagnitude)
        // The width is fixed, so full screen would be this column with the display empty around it.
        window.collectionBehavior.insert(.fullScreenNone)

        super.init(window: window)

        window.delegate = self

        let toolbar = NSToolbar(identifier: "Window")
        toolbar.delegate = self
        // The default reserves a label band, leaving the titlebar taller than System Settings'.
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar

        // Mandatory: this window and the status menu each carry a switch, and the menu is rebuilt
        // on every opening while this window stays open, so it must follow `isOn` as long as it
        // exists.
        onEveryChange(self) { window in
            window.onOff.isOn = window.listening.isOn
        }

        // After the toolbar: sized before it, the window opens taller by the toolbar's height.
        window.setContentSize(NSSize(width: Measured.width, height: Measured.height))

        // The default, kept explicit: the titlebar's material blurs a page scrolling under it.
        window.titlebarAppearsTransparent = false

        // Centred first, so a launch with nothing remembered does not open in the corner.
        window.center()
        shouldCascadeWindows = false
        Self.forgetStaleTiling()
        window.setFrameAutosaveName(Self.frameName)
        window.setFrameUsingName(Self.frameName)
        onOff.settle()
    }

    /// Drops the tiling macOS stores beside the frame once the frame shows a resize out of it: a
    /// tiled window resized would still reopen in its tile. A frame shorter than the screen area it
    /// was stored against has been resized; one at full height stays a tile. A value that is not
    /// the frame's eight numbers is left alone.
    static func forgetStaleTiling(in defaults: UserDefaults = .standard) {
        let key = "NSWindow Frame \(frameName)"
        guard let stored = defaults.string(forKey: key) else { return }
        let fields = stored.split(separator: " ")
        guard fields.count > 8 else { return }
        let numbers = fields.prefix(8).compactMap { Double($0) }
        // The frame's height against the height of the screen area it was stored against.
        guard numbers.count == 8, numbers[3] < numbers[7] else { return }
        defaults.set(fields.prefix(8).joined(separator: " "), forKey: key)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Raises the permission sheet, if this run still owes one.
    ///
    /// Marked shown when it goes up, not when dismissed: closing the window takes the sheet with
    /// it. Only while the missing permission is stopping something.
    private func presentThePermissionSheet() {
        guard permissionSheet == nil, isPermissionSheetOwed(), let window else { return }

        permissionSheet = PermissionSheet.Raised(
            over: window, permission: permission, listening: listening,
            whenEnded: { [weak self] in self?.permissionSheet = nil })
        guard permissionSheet != nil else { return }
        whenPermissionSheetShown()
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
            onOff.switch.target = self
            onOff.switch.action = #selector(toggle)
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

/// The toolbar item's view for the on/off switch: the switch, and the gap that keeps it off the
/// window's edge. The toolbar loses the size signal inside its own layout, so `settle()` is called
/// before the window first shows.
private final class SwitchItem: NSView {
    let `switch` = NSSwitch()
    private var intrinsic: NSSize

    var isOn: Bool {
        get { `switch`.state == .on }
        set { `switch`.state = newValue ? .on : .off }
    }

    init() {
        `switch`.controlSize = .large
        // The name alone: a string that is only the name has nothing to translate.
        `switch`.setAccessibilityLabel(Bundle.main.name)
        // What the switch says for now, so there is a layout to read from; corrected in `layout`.
        intrinsic = `switch`.fittingSize
        super.init(frame: .zero)
        // A group, so a screen reader reaches the switch: a toolbar item stands in for a button
        // view and wraps anything else.
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        addSubview(`switch`)
        `switch`.translatesAutoresizingMaskIntoConstraints = false
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            `switch`.leadingAnchor.constraint(equalTo: leadingAnchor),
            `switch`.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override var intrinsicContentSize: NSSize { intrinsic }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        `switch`.invalidateIntrinsicContentSize()
    }

    /// Lays the window out so the switch's place is read, then hands the toolbar the size that
    /// reading asked for, and lays it out again to take it.
    func settle() {
        window?.layoutIfNeeded()
        invalidateIntrinsicContentSize()
        window?.layoutIfNeeded()
    }

    /// Reads where the toolbar put the switch and sizes this view to match, on every pass: the
    /// toolbar places this after it, so a stale read is followed by a right one.
    override func layout() {
        super.layout()
        guard let window else { return }
        let placed = `switch`.convert(`switch`.bounds, to: nil)
        let gapAbove = window.frame.height - placed.maxY
        let gapBeside = window.frame.width - convert(bounds, to: nil).maxX
        let wanted = NSSize(width: placed.width + gapAbove - gapBeside, height: placed.height)
        guard wanted != intrinsic else { return }
        intrinsic = wanted
        invalidateIntrinsicContentSize()
    }
}
