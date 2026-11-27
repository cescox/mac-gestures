import AppKit
import Testing

/// What a keypress becomes, and what the control does with the keyboard afterwards. Both are silent
/// when wrong: a dropped modifier binds a combination nobody pressed, and a recorder that keeps the
/// keyboard swallows every combination in the window, ⌘Q included.
@MainActor
@Suite struct KeyCombinationRecorderTests {
    // MARK: - The keyboard, taken and given back

    /// Told before it has a window, it waits for one: no later render is promised before the
    /// recording itself, and arming on that one would hide the combination just taken behind *Press
    /// keys…*.
    @Test func itTakesTheKeyboardWhenItLandsInAWindowAndNotAgainAfterRecording() {
        let field = KeyCombinationRecorder.Field()
        field.pickedWith = .pointer
        let window = NSWindow.parking(NSView())
        #expect(window.firstResponder !== field, "nothing to be first responder in yet")

        window.contentView?.addSubview(field)
        #expect(window.firstResponder === field)

        field.keyDown(with: NSEvent.keyPress(9, holding: [.command]))
        field.pickedWith = .pointer
        field.combination = KeyCombination(key: 9, modifiers: .command)
        #expect(field.stringValue == KeyCombination(key: 9, modifiers: .command).symbols,
                "a render after the recording armed it again")
    }

    /// A render happens whenever anything on the page changes; retaking focus on each would pull it
    /// out of whatever the person had moved on to.
    @Test func itTakesTheKeyboardOnceAndNotOnEveryRenderAfter() {
        let (window, field) = aFieldInAWindow()

        field.arm(pickedWith: .pointer)
        #expect(window.firstResponder === field)

        window.makeFirstResponder(nil)
        field.arm(pickedWith: .pointer)
        #expect(window.firstResponder !== field, "a later arm pulled the keyboard back")
    }

    @Test func aCombinationIsTakenAndListeningStops() {
        let (_, field) = aFieldInAWindow()
        var taken: [KeyCombination] = []
        field.recorded = { taken.append($0) }
        field.arm(pickedWith: .pointer)

        field.keyDown(with: NSEvent.keyPress(12, holding: [.command]))

        #expect(taken == [KeyCombination(key: 12, modifiers: .command)])
        #expect(!field.performKeyEquivalent(with: NSEvent.keyPress(12, holding: [.command])), "still listening")
        #expect(taken.count == 1)
    }

    /// The window turns a mouse-down into focus for a view that says a click should (the platform's
    /// `needsPanelToBecomeKey`). A click the window did not turn into focus, because the previous
    /// holder refused to let go, asks nothing.
    @Test func aClickGivesItTheKeyboardAndAsksItToListen() {
        let (window, field) = aFieldInAWindow()
        #expect(field.needsPanelToBecomeKey)

        Self.click(field, in: window)
        #expect(window.firstResponder === field)
        #expect(field.stringValue.isEmpty && field.placeholderString == "Press keys…", "not listening")

        window.makeFirstResponder(nil)
        field.mouseDown(with: Self.click)
        #expect(window.firstResponder !== field)
        #expect(field.placeholderString == "Record Keys…", "listening without the keyboard")
    }

    /// A ring that stayed read as a recording that never ended. Arming on appear follows a pick
    /// from the list, and the pick says which it was.
    @Test func aCombinationTakenAfterAClickOrAPointerPickGivesTheFocusBack() {
        let (window, field) = aFieldInAWindow()
        field.recorded = { _ in }

        field.arm(pickedWith: .pointer)
        #expect(window.firstResponder === field)
        field.keyDown(with: NSEvent.keyPress(12, holding: [.command]))
        #expect(window.firstResponder !== field, "the ring stayed after a take that was armed")

        Self.click(field, in: window)
        #expect(window.firstResponder === field)
        field.keyDown(with: NSEvent.keyPress(12, holding: [.command]))
        #expect(window.firstResponder !== field, "the ring stayed after a take that was clicked for")
    }

    @Test func aCombinationTakenAfterAKeyboardPickKeepsTheFocus() {
        let (window, field) = aFieldInAWindow()
        field.recorded = { _ in }

        field.arm(pickedWith: .keyboard)
        field.keyDown(with: NSEvent.keyPress(12, holding: [.command]))

        #expect(window.firstResponder === field, "the focus went somewhere else")
    }

    /// A recorder listening is about to swallow every key in the window, and the ring is macOS's
    /// one mark for *the next key goes here*. AppKit rings only an editing field editor and this
    /// never edits, so the ring is the mask the recorder gives AppKit: the whole bezel, filled.
    @Test func itRingsWheneverItHasTheKeyboard() {
        let (window, field) = aFieldInAWindow()
        field.recorded = { _ in }
        field.frame = NSRect(x: 10, y: 40, width: 80, height: 22)

        for (how, take) in [
            ("Tabbed to", { window.makeFirstResponder(field) }),
            ("clicked", { Self.click(field, in: window) }),
            ("armed", { field.arm(pickedWith: .pointer) }),
            ("asked with Space", { window.makeFirstResponder(field); field.keyDown(with: NSEvent.keyPress(Self.space, typing: " ")) }),
        ] as [(String, () -> Void)] {
            take()
            #expect(window.firstResponder === field, Comment(rawValue: how))
            #expect(field.focusRingType != .none, Comment(rawValue: how))
            #expect(field.focusRingMaskBounds == field.bounds, Comment(rawValue: how))
            #expect(Self.ringMaskIsDrawn(by: field), Comment(rawValue: how))
            window.makeFirstResponder(nil)
        }
    }

    private static func ringMaskIsDrawn(by field: KeyCombinationRecorder.Field) -> Bool {
        let bitmap = NSBitmapImageRep.drawn(size: field.bounds.size) {
            NSColor.black.set()
            field.drawFocusRingMask()
        }
        let centre = bitmap.colorAt(x: Int(field.bounds.midX), y: Int(field.bounds.midY))
        return (centre?.alphaComponent ?? 0) > 0
    }

    /// A combination that spells a preset turns the row into that entry and removes the recorder
    /// inside the keypress; AppKit gives a removed first responder's keyboard to nothing.
    @Test func aRecorderRemovedByTheKeypressThatTookTheCombinationPassesTheFocusOn() {
        let (window, field) = aFieldInAWindow()
        let next = NSTextField(string: "next")
        window.contentView?.addSubview(next)
        field.nextKeyView = next
        field.recorded = { _ in }
        field.arm(pickedWith: .keyboard)
        let press = NSEvent.keyPress(12, holding: [.command])
        field.keyDown(with: press)

        Self.whileHandling(press) { field.removeFromSuperview() }

        #expect(window.firstResponder === next || window.firstResponder === next.currentEditor())
    }

    /// After a keyboard take that spells no preset the recorder stays; a click on the − is the
    /// pointer's doing, and passing the focus on would ring a control nobody Tabbed to.
    @Test func aRecorderRemovedByAClickAfterAKeyboardTakeDropsTheFocus() {
        let (window, field) = aFieldInAWindow()
        let next = NSTextField(string: "next")
        window.contentView?.addSubview(next)
        field.nextKeyView = next
        field.recorded = { _ in }
        field.arm(pickedWith: .keyboard)
        field.keyDown(with: NSEvent.keyPress(12, holding: [.command]))
        #expect(window.firstResponder === field, "a keyboard take keeps the focus")

        Self.whileHandling(Self.click) { field.removeFromSuperview() }

        #expect(window.firstResponder === window)
    }

    /// Queued and dequeued rather than sent, because `currentEvent` is set by the dequeue.
    private static func whileHandling(_ event: NSEvent, _ body: () -> Void) {
        NSApp.postEvent(event, atStart: true)
        _ = NSApp.nextEvent(matching: .any, until: nil, inMode: .default, dequeue: true)
        body()
    }

    @Test func aRecorderRemovedWhileListeningDropsTheFocus() {
        for input in [PointerOrKeyboard.pointer, .keyboard] {
            let (window, field) = aFieldInAWindow()
            let next = NSTextField(string: "next")
            window.contentView?.addSubview(next)
            field.nextKeyView = next
            field.arm(pickedWith: input)

            field.removeFromSuperview()

            #expect(window.firstResponder === window, "asked with \(input)")
        }
    }

    // MARK: - Focus is not listening

    /// A recorder that listened on focus would record the next Tab instead of passing it on.
    @Test func focusAloneDoesNotMakeItListen() {
        let (window, field) = aFieldInAWindow()
        var taken: KeyCombination?
        field.recorded = { taken = $0 }
        let held = KeyCombination(key: 12, modifiers: .command)
        field.combination = held

        window.makeFirstResponder(field)

        #expect(field.stringValue == held.symbols)
        #expect(!field.performKeyEquivalent(with: NSEvent.keyPress(12, holding: [.command])))
        #expect(taken == nil)
    }

    @Test func spaceOnAFocusedRecorderMakesItListen() {
        let (window, field) = aFieldInAWindow()
        var taken: KeyCombination?
        field.recorded = { taken = $0 }
        window.makeFirstResponder(field)

        field.keyDown(with: NSEvent.keyPress(Self.space, typing: " "))
        #expect(field.stringValue.isEmpty && field.placeholderString == "Press keys…")
        #expect(taken == nil, "the activating key was recorded")

        field.keyDown(with: NSEvent.keyPress(Self.tab))
        #expect(taken == KeyCombination(key: Self.tab, modifiers: []))
    }

    /// Read where the key goes rather than where the focus lands: a window in a test is never key,
    /// and a window that is not key leaves Tab from a control unanswered.
    @Test func tabOnAFocusedRecorderThatIsNotListeningGoesUpToTheWindow() {
        let (window, field) = aFieldInAWindow()
        let above = KeysPassedUp()
        above.nextResponder = field.nextResponder
        field.nextResponder = above
        var taken: KeyCombination?
        field.recorded = { taken = $0 }

        window.makeFirstResponder(field)
        field.keyDown(with: NSEvent.keyPress(Self.tab, typing: "\t", in: window))

        #expect(above.keys == [Self.tab])
        #expect(taken == nil)
    }

    private static let space: CGKeyCode = 49
    private static let tab: CGKeyCode = 48

    /// Answering one takes it before the menu bar sees it, so a recorder that answered while
    /// somebody was elsewhere would eat ⌘Q for the whole window.
    @Test func aKeyEquivalentIsRefusedUnlessThisIsWhatIsBeingTypedAt() {
        let (window, field) = aFieldInAWindow()
        var taken: KeyCombination?
        field.recorded = { taken = $0 }
        window.makeFirstResponder(nil)

        #expect(!field.performKeyEquivalent(with: NSEvent.keyPress(12, holding: [.command])))
        #expect(taken == nil)
    }

    @Test func aKeyEquivalentIsTakenWhenThisIsWhatIsBeingTypedAt() {
        let (_, field) = aFieldInAWindow()
        var taken: KeyCombination?
        field.recorded = { taken = $0 }
        field.arm(pickedWith: .pointer)

        #expect(field.performKeyEquivalent(with: NSEvent.keyPress(12, holding: [.command])))
        #expect(taken == KeyCombination(key: 12, modifiers: .command))
    }

    /// AppKit offers a key equivalent to the key window's views before the menu bar. Offered
    /// through the content view, where that walk starts. The keys are those of the standard menus
    /// SwiftUI builds, which a test cannot build without the app.
    @Test func whileListeningItTakesEveryKeyEquivalentTheMenuBarOffers() throws {
        let equivalents: [(String, NSEvent.ModifierFlags)] = [
            ("q", .command), ("h", .command), ("h", [.option, .command]), ("z", .command),
            ("z", [.shift, .command]), ("x", .command), ("c", .command), ("v", .command),
            ("a", .command), ("w", .command), ("m", .command),
        ]
        for (equivalent, flags) in equivalents {
            let (window, field) = aFieldInAWindow()
            var taken: KeyCombination?
            field.recorded = { taken = $0 }
            field.arm(pickedWith: .keyboard)
            let key = try #require(KeyboardLayout.key(for: equivalent), "no key types \(equivalent)")

            let answered = window.contentView?.performKeyEquivalent(
                with: NSEvent.keyPress(key, typing: equivalent, holding: flags))

            #expect(answered == true, "\(equivalent) went past the recorder")
            #expect(taken == KeyCombination(
                key: key, modifiers: .init(flags: CGEventFlags(rawValue: UInt64(flags.rawValue)))))
        }
    }

    // MARK: - What it shows

    /// Over a combination it asks for *new* keys, because the old ones stay what Done stores until
    /// new ones are pressed.
    @Test func aListeningRecorderSaysPressNewKeysAndShowsItsCombinationAgainAfterwards() {
        let (window, field) = aFieldInAWindow()
        let held = KeyCombination(key: 12, modifiers: .command)
        field.combination = held

        #expect(field.stringValue == held.symbols)
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.Field.spoken(held, listening: false))

        field.arm(pickedWith: .pointer)
        #expect(window.firstResponder === field)
        #expect(field.stringValue.isEmpty && field.placeholderString == "Press new keys…")
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.Field.spoken(held, listening: true))

        window.makeFirstResponder(nil)
        #expect(field.stringValue == held.symbols)
    }

    /// A recorder left before any key was pressed holds nothing; *Press keys…* there would claim a
    /// listening that has stopped.
    @Test func anEmptyRecorderThatIsNotListeningInvitesARecording() {
        let (window, field) = aFieldInAWindow()
        field.arm(pickedWith: .pointer)
        #expect(field.placeholderString == "Press keys…")

        window.makeFirstResponder(nil)

        #expect(field.stringValue.isEmpty && field.placeholderString == "Record Keys…")
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.Field.spoken(nil, listening: false))
    }

    /// Its width is fixed and a text field wraps what does not fit, so a wide placeholder made the
    /// row grow and pushed every row below it down.
    @Test func itStaysOneLineTallWhateverItSays() {
        let (window, field) = aFieldInAWindow()
        field.preferredMaxLayoutWidth = KeyCombinationRecorder.Field.width
        field.combination = KeyCombination(key: 36, modifiers: [.function, .control, .option, .shift, .command])
        let oneLine = field.intrinsicContentSize.height

        field.arm(pickedWith: .pointer)
        #expect(field.placeholderString == "Press new keys…")
        #expect(field.intrinsicContentSize.height == oneLine)

        field.combination = nil
        #expect(field.placeholderString == "Press keys…")
        #expect(field.intrinsicContentSize.height == oneLine)

        window.makeFirstResponder(nil)
        #expect(field.placeholderString == "Record Keys…")
        #expect(field.intrinsicContentSize.height == oneLine)
    }

    // MARK: - How it is drawn

    /// A text field's bezel is layer content, and AppKit paints it through the cell instead the
    /// moment a subclass overrides `draw(_:)`, leaving an opaque bezel beside a translucent one.
    @Test func itsBezelIsDrawnAsLayerContentLikeAnyTextFieldsIs() {
        #expect(KeyCombinationRecorder.Field().wantsUpdateLayer)
    }

    // MARK: - What a screen reader hears

    /// The combination is drawn as symbols a screen reader cannot say, so the state is said in
    /// words.
    @Test func whatIsSpokenFollowsWhetherItIsListeningAndWhatItHolds() {
        let held = KeyCombination(key: 12, modifiers: .command)
        #expect(KeyCombinationRecorder.Field.spoken(nil, listening: true) == "Key combination, listening")
        #expect(KeyCombinationRecorder.Field.spoken(held, listening: true) == "Key combination, listening")
        #expect(KeyCombinationRecorder.Field.spoken(nil, listening: false) == "Key combination, empty")
        #expect(KeyCombinationRecorder.Field.spoken(held, listening: false).hasPrefix("Key combination, "))
    }

    // MARK: -

    private static let click = NSEvent.mouseEvent(
        with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!

    /// Done by hand because a window never shown discards mouse events before either step.
    private static func click(_ field: KeyCombinationRecorder.Field, in window: NSWindow) {
        if field.needsPanelToBecomeKey { window.makeFirstResponder(field) }
        field.mouseDown(with: click)
    }

    private final class KeysPassedUp: NSResponder {
        var keys: [CGKeyCode] = []

        override func keyDown(with event: NSEvent) {
            keys.append(event.keyCode)
            super.keyDown(with: event)
        }
    }

    private func aFieldInAWindow() -> (NSWindow, KeyCombinationRecorder.Field) {
        let field = KeyCombinationRecorder.Field()
        return (.parking(field), field)
    }
}
