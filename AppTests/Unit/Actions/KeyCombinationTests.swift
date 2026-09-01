import CoreGraphics
import Testing

/// How a combination is posted, and how it is drawn. The first test matters most: ⌘Tab fired only
/// with each modifier as its own event, never with the flags on the key's event.
@MainActor
@Suite struct KeyCombinationTests {
    /// Modifiers go down in drawn order and up in reverse, with the flags accumulating, then
    /// draining.
    @Test func everyModifierIsPostedAsItsOwnEventWithTheFlagsAccumulating() {
        let pasteAsText = KeyCombination(key: 9, modifiers: [.option, .shift, .command])

        #expect(pasteAsText.keystrokes == [
            Keystroke(key: 58, isDown: true, flags: [.maskAlternate]),
            Keystroke(key: 56, isDown: true, flags: [.maskAlternate, .maskShift]),
            Keystroke(key: 55, isDown: true, flags: [.maskAlternate, .maskShift, .maskCommand]),
            Keystroke(key: 9, isDown: true, flags: [.maskAlternate, .maskShift, .maskCommand]),
            Keystroke(key: 9, isDown: false, flags: [.maskAlternate, .maskShift, .maskCommand]),
            Keystroke(key: 55, isDown: false, flags: [.maskAlternate, .maskShift]),
            Keystroke(key: 56, isDown: false, flags: [.maskAlternate]),
            Keystroke(key: 58, isDown: false, flags: []),
        ])
    }

    /// A modifier posted down and never up outlives the process that sent it.
    @Test func theLastEventLeavesNoFlagSet() {
        for modifiers in [KeyCombination.Modifiers.command, [.function, .control], [.option, .shift, .command]] {
            let events = KeyCombination(key: 3, modifiers: modifiers).keystrokes
            #expect(events.last?.flags == [])
            #expect(events.filter(\.isDown).count == events.filter { !$0.isDown }.count)
        }
    }

    @Test func aBareKeyIsTwoEventsAndNoFlags() {
        #expect(KeyCombination(key: 53).keystrokes == [
            Keystroke(key: 53, isDown: true, flags: []),
            Keystroke(key: 53, isDown: false, flags: []),
        ])
    }

    @Test func modifiersAreDrawnAndPressedInTheOrderMacOSWritesThem() {
        let everything: KeyCombination.Modifiers = [.command, .shift, .option, .control, .function]

        #expect(everything.spelled == "fn⌃⌥⇧⌘")
        #expect(KeyCombination(key: 3, modifiers: everything).keystrokes.prefix(5).map(\.key)
            == [63, 59, 58, 56, 55])
    }

    @Test func aCombinationAuthoredByCharacterIsDrawnAsThatCharacter() throws {
        let copy = try #require(KeyCombination("c", .command))
        #expect(copy.spelled == "⌘C")
    }

    @Test(arguments: [(CGKeyCode(53), "⎋"), (36, "↩"), (49, "␣"), (48, "⇥"), (51, "⌫")])
    func aKeyWithNoCharacterIsDrawnAsItsSymbol(key: CGKeyCode, symbol: String) {
        #expect(KeyCombination(key: key).spelled == symbol)
    }

    @Test func aKeyWithNoNameIsDrawnAsNothing() {
        #expect(KeyCombination(key: 200, modifiers: .command).spelled.isEmpty)
    }
}
