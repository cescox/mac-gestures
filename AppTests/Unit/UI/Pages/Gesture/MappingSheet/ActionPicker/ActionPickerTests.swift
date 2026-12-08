import SwiftUI
import Testing

/// The picker's own values and what it does as a pick puts it in a sheet. What the control draws is
/// in `EntryTitlesTests`, how it opens in `EntryPopUpTests`, and its list in `EntriesMenuTests`.
@MainActor @Suite struct ActionPickerTests {
    /// The keycap is an image, so the combination is said after the name rather than left to the
    /// drawing.
    @Test func anEntryIsSpokenAsItsNameThenItsCombination() {
        #expect(PickerFixture.groups[0].entries[0].spoken == "Copy, ⌘C")
        #expect(PickerFixture.groups[1].entries[0].spoken == "Mute")
    }

    /// Outside a form's row nothing beside the control names it, so it carries its own title.
    @Test func aTitleNamesTheControlForVoiceOver() throws {
        let host = NSHostingView(rootView: ActionPicker(
            groups: PickerFixture.groups, selection: "", picked: { _ in }, title: "Action"))
        host.layoutSubtreeIfNeeded()
        let popUp = try #require(host.descendants.lazy.compactMap { $0 as? EntryPopUp }.first)

        #expect(popUp.accessibilityLabel() == "Action")
    }

    @Test func aLongNameStopsAtTheCeiling() {
        let ceiling: CGFloat = 200
        let long = [ActionPicker.Group(title: nil, entries: [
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

    /// A hosted control that SwiftUI is not asked again stays at its old width, which drew a pick
    /// of *Paste as Text* squeezed into the prompt's width and truncated.
    @Test func aNewSelectionIsLaidOutAtItsOwnWidth() async throws {
        @MainActor final class Model: ObservableObject { @Published var selection = "" }
        struct Host: View {
            @ObservedObject var model: Model
            var body: some View {
                ActionPicker(groups: PickerFixture.groups, selection: model.selection, picked: { _ in },
                             prompt: "Choose…")
                    .fixedSize()
            }
        }
        let model = Model()
        let host = NSHostingView(rootView: Host(model: model))
        host.frame = NSRect(x: 0, y: 0, width: 400, height: 40)
        let window = NSWindow.parking(host)
        host.layoutSubtreeIfNeeded()
        let popUp = try #require(host.descendants.lazy.compactMap { $0 as? EntryPopUp }.first)

        model.selection = "paste-text"
        await waitForTheNextTurns()
        host.layoutSubtreeIfNeeded()

        #expect(popUp.shownID == "paste-text")
        // Compared as laid out, without the margin a frame can carry past the control, as on macOS 15.
        #expect(
            popUp.alignmentRect(forFrame: popUp.frame).width == popUp.intrinsicContentSize.width,
            "laid out at a width it no longer has")
        withExtendedLifetime(window) {}
    }

    /// Watched from before the landing, which is when a picked control acts.
    private static func landed(_ picker: ActionPicker) async throws
        -> (EntryPopUp, NSWindow, () -> Int) {
        let host = NSHostingView(rootView: picker)
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 30)
        host.layoutSubtreeIfNeeded()
        let popUp = try #require(host.descendants.lazy.compactMap { $0 as? EntryPopUp }.first)
        final class Count { var value = 0 }
        let count = Count()
        popUp.open = { _ in count.value += 1 }
        let window = NSWindow.parking(host)
        await waitForTheNextTurns()
        return (popUp, window, { count.value })
    }
}
