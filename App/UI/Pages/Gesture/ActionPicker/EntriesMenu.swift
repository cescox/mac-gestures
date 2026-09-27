import AppKit

/// The list a picker pops: entries grouped under headings, the one in force ticked, each
/// combination a keycap in a column. Popped by hand because the closed control cannot share it.
@MainActor final class EntriesMenu: NSObject {
    var groups: [ActionPicker.Group] = [] {
        didSet { if groups != oldValue { built = nil } }
    }

    var selection = "" {
        didSet { if let built { tick(built.menu) } }
    }

    var onPick: ((ActionPicker.Pick) -> Void)?

    /// How the menu is put on screen; a closure so a test can watch without a menu opening.
    var present: (NSMenu, NSMenuItem?, NSPoint, NSView) -> Void = { menu, anchor, origin, view in
        menu.popUp(positioning: anchor, at: origin, in: view)
    }

    /// Where the list pops from, in the opener's coordinates, so the entry in force lands over the
    /// name already showing. A menu insets names further than a button, hence the nudge left: it
    /// puts this where a stock pop-up puts its own.
    static let origin = NSPoint(x: -12, y: 0)

    private var built: (menu: NSMenu, appearance: NSAppearance, column: NSParagraphStyle)?

    private var openedWith = Input.pointer

    private var highlightedID: String?

    /// Built when first asked for, since most lists are never opened, and again per appearance: a
    /// keycap's colours are fixed in its bitmap.
    func menu(under appearance: NSAppearance) -> NSMenu {
        if let built, built.appearance.name == appearance.name { return built.menu }
        let column = ActionPicker.Entry.column(for: groups)
        let menu = Self.menu(for: groups, column: column, under: appearance)
        menu.delegate = self
        for item in menu.items where item.representedObject is String {
            item.target = self
            item.action = #selector(picked(_:))
        }
        tick(menu)
        built = (menu, appearance, column)
        return menu
    }

    /// Pops the list from `opener`, returning once it has closed. With no entry in force it hangs
    /// from the opener's top, trailing edges aligned. From the keyboard it lights the first entry,
    /// but only when that is the first row: under a heading it would lift the list.
    func popUp(from opener: NSView, openedWith input: Input) {
        openedWith = input
        let menu = menu(under: opener.effectiveAppearance)
        // Never narrower than the control it came from; AppKit does that only for a pop-up's own
        // menu.
        menu.minimumWidth = opener.bounds.width
        if let inForce = menu.items.first(where: { ($0.representedObject as? String) == selection }) {
            present(menu, inForce, Self.origin, opener)
            return
        }
        let firstRow = menu.items.first
        let lit = input == .keyboard && firstRow?.representedObject is String ? firstRow : nil
        present(menu, lit, NSPoint(x: opener.bounds.width - menu.size.width, y: 0), opener)
    }

    @objc func picked(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        onPick?(ActionPicker.Pick(id: id, input: openedWith))
    }

    func entry(_ id: String) -> ActionPicker.Entry? {
        groups.lazy.flatMap(\.entries).first { $0.id == id }
    }

    private func tick(_ menu: NSMenu) {
        for item in menu.items where item.representedObject is String {
            item.state = (item.representedObject as? String) == selection ? .on : .off
        }
    }

    /// Read an entry's id from `representedObject`, never `title`: with an `attributedTitle` AppKit
    /// synthesises `title` from the drawn string. No `keyEquivalent`: it is live, and ⌘C shown
    /// would fire on ⌘C.
    private static func menu(for groups: [ActionPicker.Group], column: NSParagraphStyle,
                             under appearance: NSAppearance) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        for (index, group) in groups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            if let header = group.header { menu.addItem(.sectionHeader(title: header)) }
            for entry in group.entries {
                let item = NSMenuItem(title: entry.name, action: nil, keyEquivalent: "")
                if entry.keycap != nil {
                    item.attributedTitle = entry.menuTitle(column: column, highlighted: false,
                                                           under: appearance)
                }
                item.representedObject = entry.id
                item.isEnabled = entry.isEnabled
                // Both: a menu item is announced from its accessibility title, a pop-up's value
                // from its label.
                item.setAccessibilityTitle(entry.spoken)
                item.setAccessibilityLabel(entry.spoken)
                menu.addItem(item)
            }
        }
        return menu
    }
}

extension EntriesMenu: NSMenuDelegate {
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
        id.flatMap { id in built?.menu.items.first { ($0.representedObject as? String) == id } }
    }

    private func draw(_ item: NSMenuItem?, highlighted: Bool) {
        guard let item, let built,
              let id = item.representedObject as? String,
              let entry = entry(id), entry.keycap != nil
        else { return }
        item.attributedTitle = entry.menuTitle(column: built.column, highlighted: highlighted,
                                               under: built.appearance)
    }
}
