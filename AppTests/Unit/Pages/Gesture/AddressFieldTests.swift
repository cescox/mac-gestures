import AppKit
import Testing

@MainActor
@Suite struct AddressFieldTests {
    /// An address is bound only once it has a scheme: before the colon it is a word, and binding it
    /// would fire a URL that opens nothing.
    @Test func anAddressBindsOnlyOnceItHasAScheme() {
        #expect(AddressField.address(from: "") == nil)
        #expect(AddressField.address(from: "smb") == nil)
        #expect(AddressField.address(from: "smb:") != nil)
        #expect(AddressField.address(from: "smb://pop")?.absoluteString == "smb://pop")
    }

    /// Binding waits for nothing: the write lands in memory, so an address typed and then quit is
    /// kept.
    @Test func everyKeystrokeThatParsesIsHandedOver() {
        let field = AddressTextField()
        var typed: [URL] = []
        field.typed = { typed.append($0) }

        // AppKit passes the notification's object on as the field editor and rejects anything but a
        // text view.
        let fieldEditor = NSTextView()
        for text in ["s", "smb", "smb:", "smb://pop"] {
            field.stringValue = text
            field.textDidChange(Notification(name: NSText.didChangeNotification, object: fieldEditor))
        }

        #expect(typed.map(\.absoluteString) == ["smb:", "smb://pop"])
    }

    @Test func itTakesTheKeyboardWhenItLandsInAWindowIfAsked() {
        for pick in [ActionPicker.Input.pointer, .keyboard, nil] {
            let (window, field) = Self.aFieldInAWindow(pickedWith: pick)
            #expect(Self.isEditing(field, in: window) == (pick != nil), "picked with: \(String(describing: pick))")
        }
    }

    // MARK: - The ring belongs to the keyboard

    /// A bezelled field rings whenever it is first responder, so the ring is switched off for the
    /// pointer. A click straight into the field is read off the event being delivered, which a
    /// headless test has not got.
    @Test func focusThatArrivedWithThePointerDrawsNoRing() {
        let (window, field) = Self.aFieldInAWindow(pickedWith: .pointer)
        #expect(Self.isEditing(field, in: window))
        #expect(field.focusRingType == .none)
    }

    @Test func focusThatArrivedFromTheKeyboardDrawsTheRing() {
        let (window, field) = Self.aFieldInAWindow(pickedWith: .keyboard)
        #expect(Self.isEditing(field, in: window))
        #expect(field.focusRingType == .default)

        let (other, clicked) = Self.aFieldInAWindow(pickedWith: .pointer)
        other.makeFirstResponder(nil)
        other.makeFirstResponder(clicked)
        #expect(Self.isEditing(clicked, in: other))
        #expect(clicked.focusRingType == .default, "Tabbed to after the pointer had it")
    }

    // MARK: - Return ends the editing

    @Test(arguments: [(36, "\r"), (53, "\u{1B}")])
    func returnOrEscapeEndsEditingAndGivesTheKeyboardBackIfThePointerAsked(key: CGKeyCode, typed: String) {
        let (window, field) = Self.aFieldInAWindow(pickedWith: .pointer)
        window.sendEvent(.keyPress(key, typing: typed, in: window))
        #expect(!Self.isEditing(field, in: window))
        #expect(window.firstResponder === window)
    }

    @Test func returnKeepsTheKeyboardIfTheKeyboardAsked() {
        let (window, field) = Self.aFieldInAWindow(pickedWith: .keyboard)
        window.sendEvent(.keyPress(36, typing: "\r", in: window))
        #expect(Self.isEditing(field, in: window))
    }

    // MARK: -

    private static func aFieldInAWindow(pickedWith: ActionPicker.Input?) -> (NSWindow, AddressTextField) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        let field = AddressTextField()
        field.pickedWith = pickedWith
        window.contentView?.addSubview(field)
        return (window, field)
    }

    private static func isEditing(_ field: NSTextField, in window: NSWindow) -> Bool {
        (window.firstResponder as? NSTextView)?.delegate === field
    }
}
