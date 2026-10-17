import AppKit

/// AppKit's pop-up button owning the real list, so every way of opening it is AppKit's. The closed
/// control draws its own title, as wide as that title, not the menu item's column-aligned one.
final class EntryPopUp: NSPopUpButton {
    let entries = EntriesMenu()

    init() {
        super.init(frame: .zero, pullsDown: false)
        cell = TitleCell(textCell: "", pullsDown: false)
        entries.opener = self
        // The title first, then the caller: the other order draws one frame at the old width.
        entries.onPick = { [weak self] pick in
            guard let self else { return }
            show(pick.id)
            onPick?(pick)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    private var titleCell: TitleCell { cell as! TitleCell }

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

    var isCapped = false {
        didSet {
            guard isCapped != oldValue else { return }
            show(shownID)
        }
    }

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

    /// A selection no entry carries selects a hidden last item: AppKit draws a closed pop-up's
    /// title only for a selected item, so with nothing selected the prompt was never drawn.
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

        let shown = entry.map(Self.answer) ?? prompt.map { ActionPicker.Entry(id: id, name: $0, keycap: nil) }
        titleCell.shownTitle = shown.map { $0.label(capped: isCapped, under: effectiveAppearance) }
            ?? NSAttributedString()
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

    /// Measured once per title: SwiftUI asks a hosted control for its size dozens of times in
    /// layout, and only `show` changes the title.
    override var intrinsicContentSize: NSSize {
        if let measured { return measured }
        var size = super.intrinsicContentSize
        size.width = TitleCell.chrome + ceil(titleCell.shownTitle.size().width)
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

    /// Draws the button's own title in place of the selected item's.
    final class TitleCell: NSPopUpButtonCell {
        var shownTitle = NSAttributedString()

        /// AppKit's title is not drawn: its frame truncates the title after a pick, and a hidden
        /// item gets no frame at all. Ours is drawn in `draw(withFrame:in:)`.
        override func drawTitle(_ title: NSAttributedString, withFrame frame: NSRect,
                                in controlView: NSView) -> NSRect {
            frame
        }

        /// Never drawn by `super.drawTitle`: given a frame, AppKit insets the text past its edge,
        /// so the title would sit out of line with the open list's chosen entry.
        override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
            super.draw(withFrame: cellFrame, in: controlView)
            let insets = Self.titleInsets
            let frame = NSRect(
                x: cellFrame.minX + insets.left, y: cellFrame.minY + insets.top,
                width: cellFrame.width - insets.left - insets.right,
                height: cellFrame.height - insets.top - insets.bottom)
            let inked = NSMutableAttributedString(attributedString: shownTitle)
            inked.addAttribute(.foregroundColor,
                               value: (controlView as? NSControl)?.isEnabled == false
                                   ? NSColor.disabledControlTextColor : NSColor.controlTextColor,
                               range: NSRange(location: 0, length: inked.length))
            let height = ceil(inked.size().height)
            inked.draw(
                with: NSRect(x: frame.minX, y: frame.midY - height / 2, width: frame.width, height: height),
                options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }

        /// Read from a stock pop-up showing a visible item, so the prompt lands where an entry's
        /// title does.
        static let titleInsets: NSEdgeInsets = {
            let stock = NSPopUpButton(frame: .zero, pullsDown: false)
            stock.addItem(withTitle: "Aa")
            let bounds = NSRect(origin: .zero, size: stock.intrinsicContentSize)
            let title = stock.cell!.titleRect(forBounds: bounds)
            return NSEdgeInsets(top: title.minY, left: title.minX,
                                bottom: bounds.maxY - title.maxY, right: bounds.maxX - title.maxX)
        }()

        /// Not read from an empty stock pop-up: its own minimum makes it wider, leaving spare
        /// width.
        static var chrome: CGFloat { titleInsets.left + titleInsets.right }
    }
}
