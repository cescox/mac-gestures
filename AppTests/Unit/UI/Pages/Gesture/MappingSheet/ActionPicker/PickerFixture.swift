import AppKit

enum PickerFixture {
    static let groups = [
        ActionPicker.Group(header: "Editing", entries: [
            ActionPicker.Entry(id: "copy", name: "Copy", keycap: "⌘C"),
            ActionPicker.Entry(id: "paste-text", name: "Paste as Text", keycap: "⌥⇧⌘V"),
        ]),
        ActionPicker.Group(header: "Media", entries: [
            ActionPicker.Entry(id: "mute", name: "Mute", keycap: nil),
        ]),
    ]

    /// Light, whatever the machine is set to: two drawings compared must be made under the same
    /// colours.
    @MainActor static let aqua = NSAppearance(named: .aqua)!
}
