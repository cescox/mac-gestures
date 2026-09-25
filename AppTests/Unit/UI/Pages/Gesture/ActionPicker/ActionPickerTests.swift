import SwiftUI
import Testing

/// The picker's own values and how wide it lets itself get. What the control draws is in
/// `EntryTitlesTests`, and how it opens in `EntryPopUpTests`.
@MainActor @Suite struct ActionPickerTests {
    /// The keycap is an image, so the combination is said after the name rather than left to the
    /// drawing.
    @Test func anEntryIsSpokenAsItsNameThenItsCombination() {
        #expect(PickerFixture.groups[0].entries[0].spoken == "Copy, ⌘C")
        #expect(PickerFixture.groups[1].entries[0].spoken == "Mute")
    }

    @Test func aLongNameStopsAtTheCeiling() {
        let ceiling: CGFloat = 200
        let long = [ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "long", name: String(repeating: "A Very Long Name ", count: 12), keycap: nil),
        ])]
        func fittingWidth(cappedAt maxWidth: CGFloat?) -> CGFloat {
            let picker = ActionPicker(groups: long, selection: "long", picked: { _ in }, maxWidth: maxWidth)
            return NSHostingView(rootView: picker).fittingSize.width
        }

        #expect(fittingWidth(cappedAt: ceiling) == ceiling)
        #expect(fittingWidth(cappedAt: nil) > ceiling)
    }
}
