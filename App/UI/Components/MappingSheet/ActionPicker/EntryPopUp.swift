import AppKit

/// AppKit's pop-up button owning the real list, so every way of opening it is AppKit's. The
/// closed control shows an item of its own through `usesItemFromMenu`, because the list's item
/// carries a column-aligned title.
final class EntryPopUp: NSPopUpButton {
    let entries = EntriesMenu()

    init() {
        super.init(frame: .zero, pullsDown: false)
        popUpCell.usesItemFromMenu = false
        popUpCell.menuItem = shown
        entries.opener = self
        // The title first, then the caller: the other order draws one frame at the old width.
        entries.onPick = { [weak self] pick in
            guard let self else { return }
            show(pick.id)
            onPick?(pick)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    private var popUpCell: NSPopUpButtonCell { cell as! NSPopUpButtonCell }

    private let shown = NSMenuItem()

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

    var prompt: String? {
        didSet { if prompt != oldValue { show(shownID) } }
    }

    /// A test replaces it so asking runs no menu. What `performClick` does, without the override
    /// that would turn every click into it.
    var open: (EntryPopUp) -> Void = { button in
        (button.cell as? NSPopUpButtonCell)?.performClick(withFrame: button.bounds, in: button)
    }

    /// Taken once, by `KeyboardFocus`'s rule.
    var pickedWith: PointerOrKeyboard? {
        get { focus.asked }
        set {
            focus.asked = newValue
            appearIfPlaced()
        }
    }

    private var focus = KeyboardFocus()

    /// Opens once: a menu reopening on every render could never be dismissed. Apart from the focus,
    /// since the Shortcuts list takes it on appearing but opens only once its names are read.
    private var isAskedToOpen = false
    private var hasOpened = false

    func openOnce() {
        isAskedToOpen = true
        appearIfPlaced()
    }

    /// Done on landing in a window, not on render: SwiftUI renders before placing.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        appearIfPlaced()
    }

    /// Focus before the list, so the ring is on the control when its menu is up. Deferred so the
    /// menu that picked the control has unwound; a menu opened inside that cannot be dismissed.
    private func appearIfPlaced() {
        guard window != nil else { return }
        let focuses = focus.take() == .keyboard
        let opens = isAskedToOpen && !hasOpened
        guard focuses || opens else { return }
        if opens { hasOpened = true }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window else { return }
            if focuses { window.makeFirstResponder(self) }
            if opens { open(self) }
        }
    }

    /// A selection no entry carries selects a hidden last item: VoiceOver reads a pop-up's selected
    /// item and would say nothing where the prompt is drawn.
    func show(_ id: String) {
        entries.selection = id
        let list = entries.menu(under: effectiveAppearance)
        if menu !== list {
            let unchosen = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            unchosen.isHidden = true
            list.addItem(unchosen)
            menu = list
        }
        let entry = entries.entry(id)
        let item = entry == nil ? list.items.last : list.items.first { ($0.representedObject as? String) == id }
        select(item)

        let title = entry.map(Self.answer) ?? prompt.map { ActionPicker.Entry(id: id, name: $0, keycap: nil) }
        shown.attributedTitle = title.map { $0.controlTitle(under: effectiveAppearance) } ?? NSAttributedString()
        // The prompt item holds no words until told them here.
        list.items.last?.setAccessibilityLabel(entry == nil ? prompt : nil)
        invalidateIntrinsicContentSize()
        needsDisplay = true
    }

    /// Closed, an entry shows an answer, so the list's trailing ellipsis is dropped; the prompt
    /// keeps its own.
    private static func answer(_ entry: ActionPicker.Entry) -> ActionPicker.Entry {
        guard entry.asks, entry.name.hasSuffix("…") else { return entry }
        var answer = entry
        answer.name.removeLast()
        return answer
    }

    /// A keycap's colours are fixed in its bitmap, so title and list are drawn again.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        show(shownID)
    }
}
