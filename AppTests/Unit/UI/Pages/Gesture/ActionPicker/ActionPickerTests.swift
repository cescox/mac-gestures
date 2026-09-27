import SwiftUI
import Testing

/// The picker's own values, how wide it lets itself get, and what it does as a pick puts it on a
/// row. What the control draws is in `EntryTitlesTests`, how it opens in `EntryPopUpTests`, and its
/// list in `EntriesMenuTests`.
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

    @Test func aPickedPickerThatAsksOpensAndTakesTheKeyboard() async throws {
        let (popUp, window, opened) = try await Self.landed(
            ActionPicker(groups: PickerFixture.groups, selection: "", picked: { _ in }, pickedWith: .keyboard))

        #expect(opened() == 1)
        #expect(window.firstResponder === popUp)
    }

    /// The row's pop-up holds what was just chosen, so opening its list again would ask twice.
    @Test func aPickedPickerThatIsTheAnswerTakesTheKeyboardAndStaysClosed() async throws {
        let (popUp, window, opened) = try await Self.landed(
            ActionPicker(groups: PickerFixture.groups, selection: "copy", picked: { _ in },
                         pickedWith: .keyboard, opensWhenPicked: false))

        #expect(opened() == 0)
        #expect(window.firstResponder === popUp)
    }

    /// Watched from before the landing, which is when a picked control acts.
    private static func landed(_ picker: ActionPicker) async throws
        -> (EntryPopUp, NSWindow, () -> Int) {
        let host = NSHostingView(rootView: picker)
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 30)
        host.layoutSubtreeIfNeeded()
        let popUp = try #require(descendants(of: host).lazy.compactMap { $0 as? EntryPopUp }.first)
        final class Count { var value = 0 }
        let count = Count()
        popUp.entries.present = { _, _, _, _ in count.value += 1 }
        let window = NSWindow.parking(host)
        await waitForTheNextTurns()
        return (popUp, window, { count.value })
    }

    private static func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants(of:))
    }
}
