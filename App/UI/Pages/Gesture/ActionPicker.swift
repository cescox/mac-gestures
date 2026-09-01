import AppKit
import SwiftUI

/// The control on a row that shows what is bound and lets it be changed: a pop-up whose entries are
/// grouped, each showing its key combination. Closed it hugs what it shows; open it puts the
/// combinations in a right-aligned column. Those cannot come from one string, so its own menu holds
/// one item, the label it draws, and the entries live in a separate menu popped by hand.
struct ActionPicker: NSViewRepresentable {
    /// One choosable entry. `combination` is already spelled for display, `⌥⇧⌘V`: how it is spelled
    /// is the caller's business.
    struct Entry: Equatable {
        let id: String
        let name: String
        let combination: String?

        /// The keycap is an image with nothing to read, so it is said after the name.
        var spoken: String { combination.map { "\(name), \($0)" } ?? name }
    }

    /// Entries under one heading, with a line above every group but the first. A nil header is a
    /// group set apart by its line alone: an empty string would draw a blank row.
    struct Group: Equatable {
        let header: String?
        let entries: [Entry]
    }

    let groups: [Group]
    @Binding var selection: String

    /// What the closed control draws when `selection` names no entry; a blank control reads as a
    /// fault. Nil keeps it blank.
    var prompt: String? = nil

    /// Whether the control shows its entries as soon as it appears. For a control that appeared
    /// because somebody asked the question it answers; never one that is offering, or a page of
    /// unset rows would have menus fighting to open.
    var opensOnAppear: Bool = false

    /// How wide the closed control may get, or nil for as wide as what it shows. Needed where
    /// entries are the person's own, such as Shortcuts, which can be named anything.
    var maxWidth: CGFloat? = nil

    // MARK: Drawing

    private static let nameFont = NSFont.menuFont(ofSize: 0)
    private static let comboFont = NSFont.menuFont(ofSize: NSFont.systemFontSize(for: .small))

    /// What the button draws: the name, a constant gap, then the combination as a keycap. No tab
    /// stop: in a control sized to its content a tab collapses to the next default interval, so the
    /// gap would step with the name's length. `enabled` and the appearance reach the keycap because
    /// AppKit greys only the title text, not the image inside it.
    static func label(for entry: Entry, enabled: Bool = true, capped: Bool = false,
                      under appearance: NSAppearance) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [.font: nameFont]
        // Only where there is a ceiling: AppKit draws the ellipsis once the cell is narrower than
        // its title.
        if capped {
            let truncating = NSMutableParagraphStyle()
            truncating.lineBreakMode = .byTruncatingTail
            attributes[.paragraphStyle] = truncating
        }
        let text = NSMutableAttributedString(
            string: entry.combination == nil ? entry.name : "\(entry.name)   ",
            attributes: attributes)
        if let combination = entry.combination {
            append(keycap(combination, ink: enabled ? .labelColor : .disabledControlTextColor, under: appearance),
                   to: text)
        }
        return text
    }

    /// The entries, grouped by a line and a heading, each combination right-aligned into a column.
    /// Every entry carries its id in `representedObject`; nothing may read `title`, which AppKit
    /// synthesises from the drawn string. No `keyEquivalent` is ever set: it would fire as a live
    /// shortcut.
    static func entriesMenu(for groups: [Group], under appearance: NSAppearance) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let column = NSMutableParagraphStyle()
        column.tabStops = [NSTextTab(textAlignment: .right, location: columnStop(for: groups), options: [:])]

        for (index, group) in groups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            if let header = group.header { menu.addItem(.sectionHeader(title: header)) }
            for entry in group.entries {
                let item = NSMenuItem(title: entry.name, action: nil, keyEquivalent: "")
                if entry.combination != nil {
                    item.attributedTitle = entryTitle(for: entry, column: column, highlighted: false,
                                                      under: appearance)
                }
                item.representedObject = entry.id
                // Both, because they are read in different places: a menu item is announced from
                // its title, the button's value from its label. With only the label set the menu
                // read the keycap attachment.
                item.setAccessibilityTitle(entry.spoken)
                item.setAccessibilityLabel(entry.spoken)
                menu.addItem(item)
            }
        }
        return menu
    }

    /// One entry's row: the name, a tab into the column, then the combination as a keycap. The name
    /// carries no colour of its own, so AppKit turns it white under the pointer; the keycap is a
    /// bitmap, so `highlighted` says which row it is drawn for.
    static func entryTitle(for entry: Entry, column: NSParagraphStyle, highlighted: Bool,
                           under appearance: NSAppearance) -> NSAttributedString {
        let text = NSMutableAttributedString(string: "\(entry.name)\t", attributes: [.font: nameFont])
        if let combination = entry.combination {
            append(keycap(combination, ink: highlighted ? .selectedMenuItemTextColor : .labelColor,
                          lit: highlighted, under: appearance),
                   to: text)
        }
        text.addAttribute(.paragraphStyle, value: column, range: NSRange(location: 0, length: text.length))
        return text
    }

    /// Where the combinations line up. The column is where a chip ends, so the entry that decides
    /// it has the longest name and combination together, not necessarily the longest name.
    static func columnStop(for groups: [Group]) -> CGFloat {
        let widest = groups.flatMap(\.entries).map { entry in
            let name = (entry.name as NSString).size(withAttributes: [.font: nameFont]).width
            return name + (entry.combination.map(chipWidth) ?? 0)
        }.max() ?? 0
        return widest + gap
    }

    static func chipWidth(for combination: String) -> CGFloat {
        ceil((combination as NSString).size(withAttributes: [.font: comboFont]).width) + keycapInset.width * 2
    }

    /// The space macOS leaves between a name and its key equivalent, which the chips stand in for.
    static let gap: CGFloat = 30

    private static let keycapInset = NSSize(width: 6, height: 2)

    /// The chip, a bitmap AppKit will not recolour, so it is given the ink the surrounding text
    /// will have. Its tile is the ink faded on a plain row and the highlight shaded darker on a lit
    /// one. The ink is resolved here, under the appearance the chip is for: drawing happens in a
    /// Core Animation commit, whose current appearance is not the control's.
    private static func keycap(_ text: String, ink: NSColor, lit: Bool = false,
                               under appearance: NSAppearance) -> NSImage {
        var ink = ink
        appearance.performAsCurrentDrawingAppearance { ink = ink.usingColorSpace(.sRGB) ?? ink }
        let tile = lit ? NSColor.black.withAlphaComponent(0.15) : ink.withAlphaComponent(0.18)
        let attributes: [NSAttributedString.Key: Any] = [.font: comboFont, .foregroundColor: ink]
        let inset = keycapInset
        let textSize = (text as NSString).size(withAttributes: attributes)
        let size = NSSize(width: chipWidth(for: text),
                          height: ceil(textSize.height) + inset.height * 2)
        return NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).setClip()
            tile.setFill()
            rect.fill()
            (text as NSString).draw(at: NSPoint(x: inset.width, y: inset.height), withAttributes: attributes)
            return true
        }
    }

    /// Centred on the capitals: an attachment lands on the baseline by default, which reads too
    /// low.
    private static func append(_ image: NSImage, to text: NSMutableAttributedString) {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = NSRect(x: 0, y: (nameFont.capHeight - image.size.height) / 2,
                                   width: image.size.width, height: image.size.height)
        text.append(NSAttributedString(attachment: attachment))
    }

    // MARK: The view

    /// Holds what the view is currently configured with: `makeNSView` runs once while the struct is
    /// rebuilt on every render, so a closure capturing `groups` there would go stale.
    @MainActor final class Coordinator {
        var groups: [Group] = []
        var select: (String) -> Void = { _ in }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> LabelOnlyPopUp {
        let button = LabelOnlyPopUp(frame: .zero, pullsDown: false)

        let label = NSMenu()
        label.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        button.menu = label
        button.selectItem(at: 0)

        let coordinator = context.coordinator
        button.entryFor = { id in coordinator.groups.flatMap(\.entries).first { $0.id == id } }
        button.onPick = { coordinator.select($0) }

        update(button, context: context)
        return button
    }

    func updateNSView(_ nsView: LabelOnlyPopUp, context: Context) {
        update(nsView, context: context)
    }

    /// Rebuilds only what changed; the entries menu when the groups differ.
    private func update(_ button: LabelOnlyPopUp, context: Context) {
        let coordinator = context.coordinator
        coordinator.select = { selection = $0 }
        // Before anything draws: both are read by `show`, and the groups branch below shows.
        button.isCapped = maxWidth != nil
        button.prompt = prompt

        if coordinator.groups != groups {
            coordinator.groups = groups
            // Built the same way every time, appearance changes included, so the two cannot drift
            // apart.
            let build = { [groups] in Self.entriesMenu(for: groups, under: $0) }
            button.buildEntries = build
            button.entries = build(button.effectiveAppearance)
            button.show(selection)
        } else if button.shownID != selection {
            button.show(selection)
        }
        if opensOnAppear { button.openOnce() }
    }

    /// A pop-up reports the width of its widest item, never the one on show. Here the menu holds
    /// one item, the label, so the cell's own figure already carries its insets and chevron.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: LabelOnlyPopUp, context: Context) -> CGSize? {
        var size = nsView.intrinsicContentSize
        size.width = Self.width(hugging: size.width, cappedAt: maxWidth)
        return size
    }

    /// The control's width: what it wants, or the ceiling, whichever is less. Its own function so a
    /// test can read the rule without a `Context`.
    static func width(hugging wanted: CGFloat, cappedAt ceiling: CGFloat?) -> CGFloat {
        ceiling.map { min(wanted, $0) } ?? wanted
    }
}

/// A pop-up that owns nothing but the label it draws. Its own menu holds one item; the entries are
/// popped by hand, so no selection is synced into the label.
final class LabelOnlyPopUp: NSPopUpButton {
    /// The entries, with everything they need from this control attached here: the delegate,
    /// because a drawn keycap must be told which row the pointer is on, and each item's target and
    /// action. Wired here so nothing the button stores captures the button, which would be a cycle.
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
    var onPick: ((String) -> Void)?
    private(set) var shownID = ""
    /// Whether the label is drawn to truncate. The ceiling itself is the view's.
    var isCapped = false

    /// What the label says when the selection names no entry.
    var prompt: String?

    private(set) var highlightedID: String?

    /// Whether it has shown its entries by itself already. Once, not on every render: a menu
    /// reopening on each render could never be dismissed.
    private var hasOpened = false

    /// Shows the entries without a click. Never during the render that asks for it: the view is not
    /// in a window yet, and a menu needs one. Every render asks while the entries are unshown, so
    /// the first to find a window opens them and the rest see the flag and leave.
    func openOnce() {
        guard !hasOpened else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, !hasOpened, window != nil else { return }
            hasOpened = true
            performClick(nil)
        }
    }

    /// How the entries are put on screen. A closure so a test can watch what was presented without
    /// a menu ever opening.
    var present: (NSMenu, NSMenuItem?, NSView) -> Void = { menu, anchor, view in
        menu.popUp(positioning: anchor, at: LabelOnlyPopUp.menuOrigin, in: view)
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

    /// Every way of activating this control ends here: a click, Space, the arrow keys and the
    /// accessibility actions would each open the button's own one-item menu, with nothing to
    /// choose.
    override func performClick(_ sender: Any?) {
        guard let entries else { return }

        // Pressed for as long as the entries are up: this menu belongs to nothing that would draw
        // the button. Presenting blocks until the menu goes.
        highlight(true)
        defer { highlight(false) }

        // Never narrower than the button: AppKit arranges that for a menu a pop-up owns, not one
        // handed in.
        entries.minimumWidth = bounds.width
        present(entries, entries.items.first { ($0.representedObject as? String) == shownID }, self)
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
        onPick?(id)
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
