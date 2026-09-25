import AppKit

/// A pop-up that owns nothing but the label it draws. The entries pop by hand, so no selection
/// is ever synced into the label.
final class EntryPopUp: NSPopUpButton {
    /// Made with the one item the label is drawn from: the control is nothing without it.
    init() {
        super.init(frame: .zero, pullsDown: false)
        let label = NSMenu()
        label.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        menu = label
        selectItem(at: 0)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    var groups: [ActionPicker.Group] = [] {
        didSet {
            guard groups != oldValue else { return }
            column = Self.column(for: groups)
            buildEntries()
            show(shownID)
        }
    }

    /// Handed over on every render, or a control would call a stale closure.
    var onPick: ((ActionPicker.Pick) -> Void)?

    private(set) var entries = NSMenu()

    private var column = NSParagraphStyle.default

    private(set) var shownID = ""

    /// Whether the label truncates; the ceiling itself is the view's, which knows what the row
    /// allows.
    var isCapped = false

    /// What the label says when the selection names no entry.
    var prompt: String?

    /// How far past the trailing edge the list ends while nothing is in force; the row knows what
    /// stands beside.
    var listOverhang: CGFloat = 0

    private var highlightedID: String?

    private var entriesOpenedWith = Input.pointer

    /// Once: a render happens whenever anything on the page changes, and taking the keyboard on
    /// each would pull it back from wherever the person has Tabbed on to.
    private var isAskedToFocus = false
    private var hasFocused = false

    /// Opens once: a menu reopening on every render could never be dismissed. Apart from the focus,
    /// since the Shortcuts list takes it on appearing but opens only once its names are read.
    private var isAskedToOpen = false
    private var hasOpened = false

    func openOnce() {
        isAskedToOpen = true
        appearIfPlaced()
    }

    func focusOnce() {
        isAskedToFocus = true
        appearIfPlaced()
    }

    /// Done on landing in a window, not on render: SwiftUI renders before placing, and a menu needs
    /// a window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        appearIfPlaced()
    }

    /// Does what was asked, the focus before the entries so the ring is up with the menu. Waits for
    /// the main queue: a menu popped inside another's unwinding cannot be dismissed.
    private func appearIfPlaced() {
        guard window != nil else { return }
        let focuses = isAskedToFocus && !hasFocused
        let opens = isAskedToOpen && !hasOpened
        guard focuses || opens else { return }
        if focuses { hasFocused = true }
        if opens { hasOpened = true }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window else { return }
            if focuses { window.makeFirstResponder(self) }
            if opens { performClick(nil) }
        }
    }

    /// Each new request shows the entries, hidden or not: a press, not a render, so no once. What
    /// asked is passed along because the hidden picker under a + never has the focus.
    var openRequest: ActionPicker.OpenRequest? {
        didSet {
            guard let openRequest, openRequest != oldValue else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, window != nil else { return }
                presentEntries(openedWith: openRequest.input)
            }
        }
    }

    /// A closure so a test can watch what was presented without a menu opening.
    var present: (NSMenu, NSMenuItem?, NSPoint, NSView) -> Void = { menu, anchor, origin, view in
        menu.popUp(positioning: anchor, at: origin, in: view)
    }

    /// Where the entries are popped from, in the button's own coordinates, so the entry in force
    /// lands over the button with its name on top of the name showing. A menu insets a name further
    /// than a button insets its label; the nudge left is that difference.
    static let menuOrigin = NSPoint(x: -12, y: 0)

    func show(_ id: String) {
        shownID = id
        // The prompt is an entry in no menu, so everything below is written once for both states.
        let entry = entry(id) ?? prompt.map { ActionPicker.Entry(id: id, name: $0, keycap: nil) }
        menu?.items.first?.attributedTitle = entry
            .map { Self.label(for: $0, capped: isCapped, under: effectiveAppearance) }
            ?? NSAttributedString()

        // The choice in force is ticked, set here because the menu outlives a pick and the tick
        // moves.
        for item in entries.items where item.representedObject is String {
            item.state = (item.representedObject as? String) == id ? .on : .off
        }

        // The keycap is a drawn image with nothing for VoiceOver to read, so the item the label is
        // drawn from says the words. On the item, not the button: a label on the button becomes the
        // description and the name is said twice.
        menu?.items.first?.setAccessibilityLabel(entry?.spoken)
        invalidateIntrinsicContentSize()
    }

    private func entry(_ id: String) -> ActionPicker.Entry? {
        groups.lazy.flatMap(\.entries).first { $0.id == id }
    }

    /// Read an entry's id from `representedObject`, never `title`: with an `attributedTitle` AppKit
    /// synthesises `title` from the drawn string. No `keyEquivalent`: it is live, and ⌘C shown
    /// would fire on ⌘C.
    private static func entriesMenu(for groups: [ActionPicker.Group], column: NSParagraphStyle,
                                    under appearance: NSAppearance) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        for (index, group) in groups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            if let header = group.header { menu.addItem(.sectionHeader(title: header)) }
            for entry in group.entries {
                let item = NSMenuItem(title: entry.name, action: nil, keyEquivalent: "")
                if entry.keycap != nil {
                    item.attributedTitle = entryTitle(for: entry, column: column, highlighted: false,
                                                      under: appearance)
                }
                item.representedObject = entry.id
                item.isEnabled = entry.isEnabled
                // Both, as they are read in different places: a menu item is announced from its
                // accessibility title, the button's value from its label. With only the label,
                // VoiceOver reads the drawn title, keycap placeholder and all.
                item.setAccessibilityTitle(entry.spoken)
                item.setAccessibilityLabel(entry.spoken)
                menu.addItem(item)
            }
        }
        return menu
    }

    /// Builds the entries for the appearance in force, with the delegate attached (a drawn keycap
    /// needs to be told which row the pointer is on) and each entry's target and action.
    private func buildEntries() {
        entries = Self.entriesMenu(for: groups, column: column, under: effectiveAppearance)
        entries.delegate = self
        for item in entries.items where item.representedObject is String {
            item.target = self
            item.action = #selector(picked(_:))
        }
    }

    /// A keycap's colours are fixed in its bitmap, so rebuild for the new appearance, and before
    /// anything is shown: `show` ticks the menu it finds, and a discarded one leaves the new
    /// unticked.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        buildEntries()
        show(shownID)
    }

    /// Every way of activating the control ends here: AppKit answers the others by opening the
    /// button's own one-item menu. The window's first responder says keyboard or pointer, since a
    /// click never gives a pop-up the focus.
    override func performClick(_ sender: Any?) {
        presentEntries(openedWith: window?.firstResponder === self ? .keyboard : .pointer)
    }

    private func presentEntries(openedWith input: Input) {
        entriesOpenedWith = input

        // Pressed while the entries are up: a pop-up's own menu does this, and this one's belongs
        // to nothing that would draw the button. Presenting blocks until the menu goes.
        highlight(true)
        defer { highlight(false) }

        // Never narrower than the button: AppKit arranges that for a menu a pop-up owns, not one
        // handed in.
        entries.minimumWidth = bounds.width
        // With no entry to land over the control, the list hangs from its trailing edge. If the
        // keyboard opened it, the first entry lands over the control instead, so something is lit
        // to move from.
        let anchor = entries.items.first { ($0.representedObject as? String) == shownID }
            ?? (input == .keyboard ? entries.items.first { $0.representedObject is String } : nil)
        let origin = anchor == nil
            ? NSPoint(x: bounds.width + listOverhang - entries.size.width, y: Self.menuOrigin.y)
            : Self.menuOrigin
        present(entries, anchor, origin, self)
    }

    override func mouseDown(with event: NSEvent) { performClick(self) }

    /// A screen reader does not press this by sending keys: VoiceOver performs the actions a pop-up
    /// advertises, which AppKit answers without `performClick`, leaving it on the label's own item.
    override func accessibilityPerformPress() -> Bool {
        performClick(self)
        return true
    }

    override func accessibilityPerformShowMenu() -> Bool {
        performClick(self)
        return true
    }

    /// Arrow keys open a pop-up through the cell's own one-item menu, not the entries: send them
    /// to `performClick`, as Space and VoiceOver already arrive.
    override func keyDown(with event: NSEvent) {
        guard let character = event.charactersIgnoringModifiers?.first,
              Self.opensTheMenu.contains(character)
        else { return super.keyDown(with: event) }
        performClick(self)
    }

    /// By character, not key code: a key code names a position on the keyboard, not always this
    /// key.
    private static let opensTheMenu: Set<Character> = [
        Character(UnicodeScalar(NSUpArrowFunctionKey)!),
        Character(UnicodeScalar(NSDownArrowFunctionKey)!),
    ]

    /// One update: setting the label and resizing separately draws at the old width first.
    @objc func picked(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        show(id)
        onPick?(ActionPicker.Pick(id: id, input: entriesOpenedWith))
    }
}

extension EntryPopUp: NSMenuDelegate {
    /// A keycap is a bitmap, so it is drawn again for the ground it lands on; text turns white
    /// itself.
    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        draw(itemFor(highlightedID), highlighted: false)
        highlightedID = item?.representedObject as? String
        draw(item, highlighted: true)
    }

    /// Before macOS 26.4 the delegate is not told the highlight went for the topmost open menu,
    /// which this always is, so the last row would keep a keycap drawn for the highlight.
    func menuDidClose(_ menu: NSMenu) {
        draw(itemFor(highlightedID), highlighted: false)
        highlightedID = nil
    }

    private func itemFor(_ id: String?) -> NSMenuItem? {
        id.flatMap { id in entries.items.first { ($0.representedObject as? String) == id } }
    }

    private func draw(_ item: NSMenuItem?, highlighted: Bool) {
        guard let item,
              let id = item.representedObject as? String,
              let entry = entry(id), entry.keycap != nil
        else { return }
        item.attributedTitle = Self.entryTitle(for: entry, column: column, highlighted: highlighted,
                                               under: effectiveAppearance)
    }
}
