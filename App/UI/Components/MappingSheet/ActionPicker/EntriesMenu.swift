import AppKit

/// The list a picker opens: grouped entries, the one in force ticked, combinations as keycaps in
/// a column. The pop-up takes it as its own menu, so AppKit opens and places it.
@MainActor final class EntriesMenu: NSObject {
    var groups: [ActionPicker.Group] = [] {
        didSet { if groups != oldValue { built = nil } }
    }

    var selection = "" {
        didSet { if let built { tick(built.menu) } }
    }

    var onPick: ((ActionPicker.Pick) -> Void)?

    /// Read as the list opens, to learn what opened it.
    weak var opener: NSView?

    private var built: (menu: NSMenu, appearance: NSAppearance, column: NSParagraphStyle)?

    private(set) var openedWith = PointerOrKeyboard.pointer

    private var highlightedID: String?

    /// Built on first ask, since each keycap costs a Text Input Services call, and again per
    /// appearance: a keycap's colours are fixed in its bitmap.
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
    /// synthesises `title` from the drawn string. No item carries an image, since one would reserve
    /// an icon column for all. No `keyEquivalent`: it is live, and ⌘C shown would fire on ⌘C.
    private static func menu(for groups: [ActionPicker.Group], column: NSParagraphStyle,
                             under appearance: NSAppearance) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        for (index, group) in groups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            if let title = group.title { menu.addItem(.sectionHeader(title: title)) }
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
    /// A pointer click never focuses a pop-up (it answers false to `needsPanelToBecomeKey`), so
    /// being first responder means the keyboard.
    func menuWillOpen(_ menu: NSMenu) {
        let focused = opener.map { $0.window?.firstResponder === $0 } ?? false
        openedWith = focused ? .keyboard : .pointer
    }

    /// A keycap is a bitmap, so it is drawn again for the ground it lands on or leaves.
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
