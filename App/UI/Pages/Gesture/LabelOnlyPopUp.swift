import AppKit

/// A pop-up that owns nothing but the label it draws. Its own menu holds one item; the entries are
/// popped by hand, so no selection is synced into the label.
final class LabelOnlyPopUp: NSPopUpButton {
    /// Made with the one item the label is drawn from: the control is nothing without it.
    init() {
        super.init(frame: .zero, pullsDown: false)
        let label = NSMenu()
        label.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        menu = label
        selectItem(at: 0)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// The entries, with everything they need wired here: the delegate, because a drawn keycap
    /// must be told which row the pointer is on, and each target and action. Wired here so nothing
    /// the control stores captures it: a closure held by the button that captures it is a cycle.
    var entries: NSMenu? {
        didSet {
            entries?.delegate = self
            for item in entries?.items ?? [] where item.representedObject is String {
                item.target = self
                item.action = #selector(picked(_:))
            }
        }
    }
    var entryFor: ((String) -> ActionPicker.Entry?)?
    var onPick: ((ActionPicker.Pick) -> Void)?
    private(set) var shownID = ""
    /// Whether the label is drawn to truncate. The ceiling itself is the view's.
    var isCapped = false

    /// What the label says when the selection names no entry.
    var prompt: String?

    /// How far past the trailing edge the list ends while nothing is in force; the row knows what
    /// stands beside.
    var listOverhang: CGFloat = 0

    private(set) var highlightedID: String?

    /// What it was asked to do as it appears, and what it has done. Remembered, since the ask
    /// arrives during the render, before there is a window. Each once and each on its own: a render
    /// happens on any page change, and the two asks need not arrive together.
    private var asked = OnAppear()
    private var done = OnAppear()

    private struct OnAppear {
        var focus = false
        var open = false
    }

    func openOnce() {
        asked.open = true
        appearIfPlaced()
    }

    func focusOnce() {
        asked.focus = true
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
        let focus = asked.focus && !done.focus
        let open = asked.open && !done.open
        guard window != nil, focus || open else { return }
        if focus { done.focus = true }
        if open { done.open = true }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window else { return }
            if focus { window.makeFirstResponder(self) }
            if open { performClick(nil) }
        }
    }

    /// Shows the entries every time it is asked, after the same wait as `openOnce`. What asked is
    /// passed along because the control cannot tell: the + has the focus, the hidden picker never
    /// does.
    func open(pressedWith input: ActionPicker.Input) {
        DispatchQueue.main.async { [weak self] in
            guard let self, window != nil else { return }
            openedFromKeyboard = input == .keyboard
            performClick(nil)
        }
    }

    private var openedFromKeyboard = false

    /// A closure so a test can watch what was presented without a menu opening.
    var present: (NSMenu, NSMenuItem?, NSPoint, NSView) -> Void = { menu, anchor, origin, view in
        menu.popUp(positioning: anchor, at: origin, in: view)
    }

    /// Where the entries are popped from, in the button's own coordinates, so the entry in force
    /// lands over the button with its name on top of the name showing. A menu insets a name further
    /// than a button insets its label; the nudge left is that difference.
    static let menuOrigin = NSPoint(x: -12, y: 0)

    /// Redrawn here, not only by AppKit: the label carries a keycap it will not grey.
    override var isEnabled: Bool {
        didSet { show(shownID) }
    }

    func show(_ id: String) {
        shownID = id
        // The prompt is an entry in no menu, so everything below is written once for both states.
        let entry = entryFor?(id) ?? prompt.map { ActionPicker.Entry(id: id, name: $0, combination: nil) }
        menu?.items.first?.attributedTitle = entry
            .map { ActionPicker.label(for: $0, enabled: isEnabled, capped: isCapped, under: effectiveAppearance) }
            ?? NSAttributedString()

        // The choice in force is ticked, set here because the menu outlives a pick and the tick
        // moves.
        for item in entries?.items ?? [] where item.representedObject is String {
            item.state = (item.representedObject as? String) == id ? .on : .off
        }

        // The keycap is a drawn image with nothing for VoiceOver to read, so the item the label is
        // drawn from says the words. On the item, not the button: a label on the button becomes the
        // description and the name is said twice.
        menu?.items.first?.setAccessibilityLabel(entry?.spoken)
        invalidateIntrinsicContentSize()
    }

    /// A keycap is coloured for the appearance it was built under, so it is built again for the new
    /// one. The entries are replaced before `show` ticks the entry in force, or the new menu has
    /// none.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        entries = buildEntries?(effectiveAppearance) ?? entries
        show(shownID)
    }

    /// How to build the entries menu for an appearance, so an appearance change can build it again.
    var buildEntries: ((NSAppearance) -> NSMenu)?

    /// Every way of activating the control ends here: AppKit would otherwise open the button's own
    /// one-item menu. Disabled, none opens anything; `mouseDown` skips AppKit's check, so it is
    /// made here.
    override func performClick(_ sender: Any?) {
        guard isEnabled, let entries else { return }

        // Pressed for as long as the entries are up: this menu belongs to nothing that would draw
        // the button. Presenting blocks until the menu goes.
        highlight(true)
        defer { highlight(false) }

        // Never narrower than the button: AppKit arranges that for a menu a pop-up owns, not one
        // handed in.
        entries.minimumWidth = bounds.width
        // With no entry to land over the control, the list hangs from its trailing edge. If the
        // keyboard opened it, the first entry lands over the control instead, so something is lit
        // to move from.
        let fromKeyboard = openedFromKeyboard || window?.firstResponder === self
        openedFromKeyboard = false
        let anchor = entries.items.first { ($0.representedObject as? String) == shownID }
            ?? (fromKeyboard ? entries.items.first { $0.representedObject is String } : nil)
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
        onPick?(ActionPicker.Pick(id: id, input: window?.firstResponder === self ? .keyboard : .pointer))
    }
}

extension LabelOnlyPopUp: NSMenuDelegate {
    /// A keycap is a bitmap, so it is drawn again for the ground it lands on; text turns white
    /// itself.
    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        draw(itemFor(highlightedID), highlighted: false)
        highlightedID = item?.representedObject as? String
        draw(item, highlighted: true)
    }

    /// Before macOS 26.4 a closing menu may not report the highlight gone, which leaves the last
    /// row's keycap drawn for a blue background.
    func menuDidClose(_ menu: NSMenu) {
        draw(itemFor(highlightedID), highlighted: false)
        highlightedID = nil
    }

    private func itemFor(_ id: String?) -> NSMenuItem? {
        id.flatMap { id in entries?.items.first { ($0.representedObject as? String) == id } }
    }

    private func draw(_ item: NSMenuItem?, highlighted: Bool) {
        guard let item,
              let id = item.representedObject as? String,
              let entry = entryFor?(id),
              let column = item.attributedTitle?
                  .attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        else { return }
        item.attributedTitle = ActionPicker.entryTitle(for: entry, column: column, highlighted: highlighted,
                                                       under: effectiveAppearance)
    }
}
