import AppKit

enum PickerFixture {
    static let groups = [
        ActionPicker.Group(title: "Editing", entries: [
            ActionPicker.Entry(id: "copy", name: "Copy", keycap: "⌘C"),
            ActionPicker.Entry(id: "paste-text", name: "Paste as Text", keycap: "⌥⇧⌘V"),
        ]),
        ActionPicker.Group(title: "Media", entries: [
            ActionPicker.Entry(id: "mute", name: "Mute", keycap: nil),
        ]),
    ]

    /// Light, whatever the machine is set to: two drawings compared must be made under the same
    /// colours.
    @MainActor static let aqua = NSAppearance(named: .aqua)!

    static func item(_ id: String, in menu: NSMenu) -> NSMenuItem? {
        menu.items.first { ($0.representedObject as? String) == id }
    }
}
