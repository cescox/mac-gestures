import AppKit
import Testing

/// What a keypress becomes, and what the control does with the keyboard afterwards. Both are silent
/// when wrong: a dropped modifier binds a combination nobody pressed, and a recorder that keeps the
/// keyboard swallows every combination in the window, ⌘Q included.
@MainActor
@Suite struct KeyCombinationRecorderTests {
    // MARK: - What was held when the key went down

    @Test func everyModifierAKeyCombinationCanCarryIsKept() {
        #expect(KeyCombination.Modifiers([.function]) == .function)
        #expect(KeyCombination.Modifiers([.control]) == .control)
        #expect(KeyCombination.Modifiers([.option]) == .option)
        #expect(KeyCombination.Modifiers([.shift]) == .shift)
        #expect(KeyCombination.Modifiers([.command]) == .command)
        #expect(
            KeyCombination.Modifiers([.function, .control, .option, .shift, .command])
                == [.function, .control, .option, .shift, .command])
    }

    /// Caps Lock is not a modifier a combination carries; kept, it would make one keypress record
    /// as two combinations.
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

    /// Told before it has a window, it waits for one: no later render is promised before the
    /// recording itself, and arming on that one would hide the combination just taken behind *Press
    /// keys…*.
    @Test func itTakesTheKeyboardWhenItLandsInAWindowAndNotAgainAfterRecording() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        let field = RecordingField()
        field.pickedWith = .pointer
        #expect(window.firstResponder !== field, "nothing to be first responder in yet")

        window.contentView?.addSubview(field)
        #expect(window.firstResponder === field)

        field.keyDown(with: NSEvent.keyPress(9, holding: [.command]))
        field.pickedWith = .pointer
        field.combination = KeyCombination(key: 9, modifiers: .command)
        #expect(field.stringValue == KeyCombination(key: 9, modifiers: .command).spelled,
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

    private static func ringMaskIsDrawn(by field: RecordingField) -> Bool {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(field.bounds.width), pixelsHigh: Int(field.bounds.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.black.set()
        field.drawFocusRingMask()
        NSGraphicsContext.restoreGraphicsState()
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
        for input in [ActionPicker.Input.pointer, .keyboard] {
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

        #expect(field.stringValue == held.spelled)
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

    /// Tab on a focused recorder that is not listening goes up to the window, which walks the key
    /// view loop. Only Space is answered unasked.
    @Test func tabOnAFocusedRecorderThatIsNotListeningMovesTheFocusOn() {
        let (window, field) = aFieldInAWindow()
        let after = NSTextField(string: "after")
        window.contentView?.addSubview(after)
        field.nextKeyView = after
        var taken: KeyCombination?
        field.recorded = { taken = $0 }

        window.makeFirstResponder(field)
        window.sendEvent(NSEvent.keyPress(Self.tab, typing: "\t", in: window))

        #expect((window.firstResponder as? NSTextView)?.delegate === after)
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

    // MARK: - What it shows

    /// While listening it says so, whatever it holds; once the keyboard is let go without a press,
    /// what it held is back.
    @Test func aListeningRecorderSaysPressKeysAndShowsItsCombinationAgainAfterwards() {
        let (window, field) = aFieldInAWindow()
        let held = KeyCombination(key: 12, modifiers: .command)
        field.combination = held

        #expect(field.stringValue == held.spelled)
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.spoken(held, listening: false))

        field.arm(pickedWith: .pointer)
        #expect(window.firstResponder === field)
        #expect(field.stringValue.isEmpty && field.placeholderString == "Press keys…")
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.spoken(held, listening: true))

        window.makeFirstResponder(nil)
        #expect(field.stringValue == held.spelled)
    }

    /// A recorder left before any key was pressed holds nothing; *Press keys…* there would claim a
    /// listening that has stopped.
    @Test func anEmptyRecorderThatIsNotListeningInvitesARecording() {
        let (window, field) = aFieldInAWindow()
        field.arm(pickedWith: .pointer)
        #expect(field.placeholderString == "Press keys…")

        window.makeFirstResponder(nil)

        #expect(field.stringValue.isEmpty && field.placeholderString == "Record Keys…")
        #expect(field.accessibilityLabel() == KeyCombinationRecorder.spoken(nil, listening: false))
    }

    /// Its width is fixed and a text field wraps what does not fit, so a wide placeholder made the
    /// row grow and pushed every row below it down.
    @Test func itStaysOneLineTallWhateverItSays() {
        let (window, field) = aFieldInAWindow()
        field.preferredMaxLayoutWidth = RecordingField.width
        field.combination = KeyCombination(key: 36, modifiers: [.function, .control, .option, .shift, .command])
        let oneLine = field.intrinsicContentSize.height

        field.arm(pickedWith: .pointer)
        #expect(field.placeholderString == "Press keys…")
        #expect(field.intrinsicContentSize.height == oneLine)

        field.combination = nil
        window.makeFirstResponder(nil)
        #expect(field.placeholderString == "Record Keys…")
        #expect(field.intrinsicContentSize.height == oneLine)
    }

    // MARK: - How it is drawn

    /// A text field's bezel is layer content, and AppKit paints it through the cell instead the
    /// moment a subclass overrides `draw(_:)`, leaving an opaque bezel beside a translucent one.
    @Test func itsBezelIsDrawnAsLayerContentLikeAnyTextFieldsIs() {
        #expect(RecordingField().wantsUpdateLayer)
    }

    // MARK: - What a screen reader hears

    /// The combination is drawn as symbols a screen reader cannot say, so the state is said in
    /// words.
    @Test func whatIsSpokenFollowsWhetherItIsListeningAndWhatItHolds() {
        let held = KeyCombination(key: 12, modifiers: .command)
        #expect(KeyCombinationRecorder.spoken(nil, listening: true) == "Key combination, listening")
        #expect(KeyCombinationRecorder.spoken(held, listening: true) == "Key combination, listening")
        #expect(KeyCombinationRecorder.spoken(nil, listening: false) == "Key combination, empty")
        #expect(KeyCombinationRecorder.spoken(held, listening: false).hasPrefix("Key combination, "))
    }

    // MARK: -

    private static let click = NSEvent.mouseEvent(
        with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!

    /// Done by hand because a window never shown discards mouse events before either step.
    private static func click(_ field: RecordingField, in window: NSWindow) {
        if field.needsPanelToBecomeKey { window.makeFirstResponder(field) }
        field.mouseDown(with: click)
    }

    /// A real window, because first responder is a window's to hand out. Never ordered on screen.
    private func aFieldInAWindow() -> (NSWindow, RecordingField) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        let field = RecordingField()
        window.contentView?.addSubview(field)
        return (window, field)
    }
}
