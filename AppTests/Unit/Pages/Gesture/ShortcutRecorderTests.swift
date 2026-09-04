import AppKit
import Testing

/// The control that takes a key combination from the keyboard. A dropped modifier binds a
/// combination nobody pressed, and a recorder that keeps the keyboard swallows every combination in
/// the window, ⌘Q included, until something else is clicked.
@MainActor
@Suite struct ShortcutRecorderTests {
    // MARK: - What was held when the key went down

    @Test func everyModifierAShortcutCanCarryIsKept() {
        #expect(KeyCombination.Modifiers([.function]) == .function)
        #expect(KeyCombination.Modifiers([.control]) == .control)
        #expect(KeyCombination.Modifiers([.option]) == .option)
        #expect(KeyCombination.Modifiers([.shift]) == .shift)
        #expect(KeyCombination.Modifiers([.command]) == .command)
        #expect(
            KeyCombination.Modifiers([.function, .control, .option, .shift, .command])
                == [.function, .control, .option, .shift, .command])
    }

    /// `NSEvent` reports Caps Lock alongside the modifiers a shortcut carries; kept, it would make
    /// one keypress record as two combinations.
    @Test func capsLockIsNotOneOfThem() {
        #expect(KeyCombination.Modifiers([.capsLock]) == [])
        #expect(KeyCombination.Modifiers([.capsLock, .command]) == .command)
    }

    /// Nor is the numeric keypad, which `NSEvent` sets for every keypad key.
    @Test func theNumericKeypadIsNotOneOfThemEither() {
        #expect(KeyCombination.Modifiers([.numericPad]) == [])
        #expect(KeyCombination.Modifiers([.numericPad, .shift]) == .shift)
    }

    @Test func nothingHeldIsNoModifiers() {
        #expect(KeyCombination.Modifiers([]) == [])
    }

    // MARK: - The keyboard, taken and given back

    /// Armed once, not on every render: a render happens whenever anything on the page changes, and
    /// retaking focus would pull it off whatever the person moved on to.
    @Test func itTakesTheKeyboardOnceAndNotOnEveryRenderAfter() {
        let (window, button) = aButtonInAWindow()

        button.arm()
        #expect(window.firstResponder === button)

        window.makeFirstResponder(nil)
        button.arm()
        #expect(window.firstResponder !== button, "a later arm pulled the keyboard back")
    }

    /// While the recorder holds the keyboard, every combination in the window is being swallowed.
    @Test func aCombinationIsTakenAndTheKeyboardGivenBack() {
        let (window, button) = aButtonInAWindow()
        var taken: KeyCombination?
        button.recorded = { taken = $0 }
        button.arm()

        button.keyDown(with: keyPress(code: 12, holding: [.command]))

        #expect(taken == KeyCombination(key: 12, modifiers: .command))
        #expect(window.firstResponder !== button, "the recorder kept the keyboard")
    }

    /// Answering one takes it before the menu bar sees it, so a recorder that answered while
    /// somebody was elsewhere would eat ⌘Q for the whole window.
    @Test func aKeyEquivalentIsRefusedUnlessThisIsWhatIsBeingTypedAt() {
        let (window, button) = aButtonInAWindow()
        var taken: KeyCombination?
        button.recorded = { taken = $0 }
        window.makeFirstResponder(nil)

        #expect(!button.performKeyEquivalent(with: keyPress(code: 12, holding: [.command])))
        #expect(taken == nil)
    }

    @Test func aKeyEquivalentIsTakenWhenThisIsWhatIsBeingTypedAt() {
        let (_, button) = aButtonInAWindow()
        var taken: KeyCombination?
        button.recorded = { taken = $0 }
        button.arm()

        #expect(button.performKeyEquivalent(with: keyPress(code: 12, holding: [.command])))
        #expect(taken == KeyCombination(key: 12, modifiers: .command))
    }

    // MARK: - What a screen reader hears

    /// The combination is drawn as symbols a screen reader cannot say, so the state is said in
    /// words.
    @Test func aHeldCombinationIsSpokenAndAnEmptyOneSaysItIsListening() {
        #expect(ShortcutRecorder.spoken(nil) == "Shortcut, listening")
        #expect(
            ShortcutRecorder.spoken(KeyCombination(key: 12, modifiers: .command))
                .hasPrefix("Shortcut, "))
    }

    // MARK: -

    /// A real window, because first responder is a window's to hand out. Never ordered on screen.
    private func aButtonInAWindow() -> (NSWindow, RecordingButton) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        let button = RecordingButton()
        window.contentView?.addSubview(button)
        return (window, button)
    }

    private func keyPress(code: CGKeyCode, holding flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
            context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
            keyCode: code)!
    }
}
