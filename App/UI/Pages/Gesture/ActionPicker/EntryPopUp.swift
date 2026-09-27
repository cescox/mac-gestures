import AppKit

/// The pop-up a picker shows: the entry in force as its label. The entries pop by hand, so no
/// selection is ever synced into the label.
final class EntryPopUp: NSPopUpButton {
    let entries = EntriesMenu()

    /// Made with the one item the label is drawn from: the control is nothing without it.
    init() {
        super.init(frame: .zero, pullsDown: false)
        let label = NSMenu()
        label.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        menu = label
        selectItem(at: 0)
        // The title first, then the caller: the other order draws one frame at the old width.
        entries.onPick = { [weak self] pick in
            guard let self else { return }
            show(pick.id)
            onPick?(pick)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    var groups: [ActionPicker.Group] {
        get { entries.groups }
        set {
            guard newValue != entries.groups else { return }
            entries.groups = newValue
            show(shownID)
        }
    }

    /// Handed over on every render, or a control would call a stale closure.
    var onPick: ((ActionPicker.Pick) -> Void)?

    var shownID: String { entries.selection }

    /// Truncation only; the ceiling itself is the view's, which knows what the row allows.
    var isCapped = false {
        didSet { if isCapped != oldValue { show(shownID) } }
    }

    var prompt: String? {
        didSet { if prompt != oldValue { show(shownID) } }
    }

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

    func show(_ id: String) {
        entries.selection = id
        // The prompt is an entry in no menu, so everything below is written once for both states.
        let entry = entries.entry(id) ?? prompt.map { ActionPicker.Entry(id: id, name: $0, keycap: nil) }
        menu?.items.first?.attributedTitle = entry
            .map { $0.label(capped: isCapped, under: effectiveAppearance) }
            ?? NSAttributedString()

        // The keycap is a drawn image with nothing for VoiceOver to read, so the item the label is
        // drawn from says the words. On the item, not the button: a label on the button becomes the
        // description and the name is said twice.
        menu?.items.first?.setAccessibilityLabel(entry?.spoken)
        invalidateIntrinsicContentSize()
    }

    /// Measured once per label: SwiftUI asks dozens of times while laying out, and `show` is the
    /// only place the label changes.
    override var intrinsicContentSize: NSSize {
        if let measured { return measured }
        let size = super.intrinsicContentSize
        measured = size
        return size
    }

    override func invalidateIntrinsicContentSize() {
        measured = nil
        super.invalidateIntrinsicContentSize()
    }

    private var measured: NSSize?

    /// A keycap's colours are fixed in its bitmap, so title and list are drawn again.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        show(shownID)
    }

    /// Every way of activating the control ends here: AppKit answers the others by opening the
    /// button's own one-item menu. The window's first responder says keyboard or pointer, since a
    /// click never gives a pop-up the focus.
    override func performClick(_ sender: Any?) {
        presentEntries(openedWith: window?.firstResponder === self ? .keyboard : .pointer)
    }

    /// Pressed while the list is up, as a pop-up's own menu would be. Popping blocks until the menu
    /// goes, so the two brackets are its whole life.
    private func presentEntries(openedWith input: Input) {
        highlight(true)
        defer { highlight(false) }
        entries.popUp(from: self, openedWith: input)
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
}
