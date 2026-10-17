import CoreGraphics
import Testing

/// How a combination is posted, drawn and kept. The first test matters most: ⌘Tab fired only with
/// each modifier as its own event, never with the flags on the key's event.
@MainActor
@Suite struct KeyCombinationTests {
    @Test func everyModifierIsPostedAsItsOwnEventWithTheFlagsAccumulating() {
        let pasteAsText = KeyCombination(key: 9, modifiers: [.option, .shift, .command])

        #expect(pasteAsText.pressing == [
            Keystroke(key: 58, isDown: true, flags: [.maskAlternate]),
            Keystroke(key: 56, isDown: true, flags: [.maskAlternate, .maskShift]),
            Keystroke(key: 55, isDown: true, flags: [.maskAlternate, .maskShift, .maskCommand]),
            Keystroke(key: 9, isDown: true, flags: [.maskAlternate, .maskShift, .maskCommand]),
        ])
        #expect(pasteAsText.releasing == [
            Keystroke(key: 9, isDown: false, flags: [.maskAlternate, .maskShift, .maskCommand]),
            Keystroke(key: 55, isDown: false, flags: [.maskAlternate, .maskShift]),
            Keystroke(key: 56, isDown: false, flags: [.maskAlternate]),
            Keystroke(key: 58, isDown: false, flags: []),
        ])
    }

    /// A modifier posted down and never up outlives the process that sent it.
    @Test func theLastEventLeavesNoFlagSet() {
        for modifiers in [KeyCombination.Modifiers.command, [.function, .control], [.option, .shift, .command]] {
            let combination = KeyCombination(key: 3, modifiers: modifiers)
            let events = combination.pressing + combination.releasing
            #expect(events.last?.flags == [])
            #expect(events.filter(\.isDown).count == events.filter { !$0.isDown }.count)
        }
    }

    @Test func aBareKeyIsTwoEventsAndNoFlags() {
        #expect(KeyCombination(key: 53).pressing == [Keystroke(key: 53, isDown: true, flags: [])])
        #expect(KeyCombination(key: 53).releasing == [Keystroke(key: 53, isDown: false, flags: [])])
    }

    @Test func modifiersAreDrawnAndPressedInTheOrderMacOSWritesThem() {
        let everything: KeyCombination.Modifiers = [.command, .shift, .option, .control, .function]

        #expect(everything.symbols == "fn⌃⌥⇧⌘")
        #expect(KeyCombination(key: 3, modifiers: everything).pressing.prefix(5).map(\.key)
            == [63, 59, 58, 56, 55])
    }

    @Test func aCombinationAuthoredByCharacterIsDrawnAsThatCharacter() throws {
        let copy = try #require(KeyCombination("c", .command))
        #expect(copy.symbols == "⌘C")
    }

    @Test(arguments: [(CGKeyCode(53), "⎋"), (36, "↩"), (49, "␣"), (48, "⇥"), (51, "⌫")])
    func aKeyWithNoCharacterIsDrawnAsItsSymbol(key: CGKeyCode, symbol: String) {
        #expect(KeyCombination(key: key).symbols == symbol)
    }

    @Test func aKeyWithNoNameIsDrawnAsNothing() {
        #expect(KeyCombination(key: 200, modifiers: .command).symbols.isEmpty)
    }

    // MARK: - What was held when the key went down

    @Test func everyModifierAKeyCombinationCanCarryIsKept() {
        #expect(KeyCombination.Modifiers(flags: .maskSecondaryFn) == .function)
        #expect(KeyCombination.Modifiers(flags: .maskControl) == .control)
        #expect(KeyCombination.Modifiers(flags: .maskAlternate) == .option)
        #expect(KeyCombination.Modifiers(flags: .maskShift) == .shift)
        #expect(KeyCombination.Modifiers(flags: .maskCommand) == .command)
        #expect(
            KeyCombination.Modifiers(flags: [.maskSecondaryFn, .maskControl, .maskAlternate, .maskShift, .maskCommand])
                == [.function, .control, .option, .shift, .command])
    }

    /// An event reports Caps Lock alongside real modifiers; kept, one keypress records as two.
    @Test func capsLockIsNotOneOfThem() {
        #expect(KeyCombination.Modifiers(flags: .maskAlphaShift) == [])
        #expect(KeyCombination.Modifiers(flags: [.maskAlphaShift, .maskCommand]) == .command)
    }

    @Test func theNumericKeypadIsNotOneOfThemEither() {
        #expect(KeyCombination.Modifiers(flags: .maskNumericPad) == [])
        #expect(KeyCombination.Modifiers(flags: [.maskNumericPad, .maskShift]) == .shift)
    }

    /// macOS adds fn to arrows and navigation keys by itself; kept, an fn nobody pressed would
    /// post.
    @Test func fnIsDroppedWhereMacOSAddsItByItself() {
        let rightArrow: CGKeyCode = 124, f5: CGKeyCode = 96, forwardDelete: CGKeyCode = 117, letterF: CGKeyCode = 3
        #expect(KeyCombination(key: rightArrow, modifiers: [.function, .option, .command]).modifiers == [.option, .command])
        #expect(KeyCombination(key: f5, modifiers: .function).modifiers == [])
        #expect(KeyCombination(key: forwardDelete, modifiers: .function).modifiers == [])
        #expect(KeyCombination(key: letterF, modifiers: [.function, .control]).modifiers == [.function, .control])
    }

    @Test func nothingHeldIsNoModifiers() {
        #expect(KeyCombination.Modifiers(flags: []) == [])
    }
}
