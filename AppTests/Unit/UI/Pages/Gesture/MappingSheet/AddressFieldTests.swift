import AppKit
import Testing

@MainActor
@Suite struct AddressFieldTests {
    /// A bare word, a scheme alone, an empty host, or a host with a port (which parses with the
    /// host as its scheme) would each fire a URL that opens nothing.
    @Test func anAddressIsSomethingThisMacCanOpen() {
        for text in ["", "smb", "smb:", "https:", "https://", "apple.com:8080", "localhost:3000"] {
            #expect(AddressField.address(from: text) == nil, "\(text)")
        }
        #expect(AddressField.address(from: "smb://pop")?.absoluteString == "smb://pop")
        #expect(AddressField.address(from: "https://apple.com")?.absoluteString == "https://apple.com")
        #expect(AddressField.address(from: "mailto:someone@example.com") != nil)
    }

    /// An address edited into something that is not one takes the old one back rather than leaving
    /// it bound under text that no longer says it.
    @Test func everyKeystrokeIsHandedOver() {
        let field = AddressField.Field()
        var typed: [URL?] = []
        field.typed = { typed.append($0) }

        // AppKit passes the notification's object on as the field editor and rejects anything but a
        // text view.
        let fieldEditor = NSTextView()
        for text in ["s", "smb:", "smb://pop", "smb://"] {
            field.stringValue = text
            field.textDidChange(Notification(name: NSText.didChangeNotification, object: fieldEditor))
        }

        #expect(typed.map { $0?.absoluteString } == [nil, nil, "smb://pop", nil])
    }

    @Test func itTakesTheKeyboardWhenItLandsInAWindowIfAsked() {
        for pick in [PointerOrKeyboard.pointer, .keyboard, nil] {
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

    private static func aFieldInAWindow(pickedWith: PointerOrKeyboard?) -> (NSWindow, AddressField.Field) {
        let field = AddressField.Field()
        field.pickedWith = pickedWith
        return (.parking(field), field)
    }

    private static func isEditing(_ field: NSTextField, in window: NSWindow) -> Bool {
        (window.firstResponder as? NSTextView)?.delegate === field
    }
}
