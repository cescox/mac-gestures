import AppKit
import SwiftUI

/// The field a URL action's address is typed into. It holds what was typed: an address binds only
/// once it parses, so reading it back would erase keystrokes before the scheme is finished. Focus
/// ring is the keyboard's: clicked in, only the caret shows; Tabbed to, it rings. Return and Escape
/// end editing. AppKit's field, because a SwiftUI one in a form draws as bare text.
struct AddressField: NSViewRepresentable {
    let address: String
    /// Which input picked the field, if it should take the keyboard on appearing.
    let pickedWith: Input?
    let typed: @MainActor (URL) -> Void

    func makeNSView(context: Context) -> AddressTextField {
        let field = AddressTextField()
        field.stringValue = address
        field.pickedWith = pickedWith
        return field
    }

    /// Handed over on every render, or the field would call a stale closure.
    func updateNSView(_ field: AddressTextField, context: Context) {
        field.typed = typed
    }

    /// An address is something with a scheme; binding a bare word would fire a URL that opens
    /// nothing.
    static func address(from text: String) -> URL? {
        guard let url = URL(string: text), url.scheme != nil else { return nil }
        return url
    }
}

final class AddressTextField: NSTextField, NSTextFieldDelegate {
    var typed: (@MainActor (URL) -> Void)?

    var pickedWith: Input? {
        get { focus.asked }
        set { focus.asked = newValue }
    }

    /// Cleared when editing ends, so a field returned to is read afresh: a click after a
    /// keyboard session shows no ring, and Tab after a click does.
    private var focus = Focus()

    init() {
        super.init(frame: .zero)
        bezelStyle = .roundedBezel
        // Not localised: a URL, which a translator could only copy back.
        placeholderString = "https://…"
        setAccessibilityLabel(String(
            localized: "Web address",
            comment: "VoiceOver, for the field a URL action's address is typed into."))
        delegate = self
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, focus.take() != nil else { return }
        window.makeFirstResponder(self)
    }

    /// The ring is decided as focus arrives, and the field editor copies it. A click is read
    /// from the event being handled: the window focuses a clicked field before `mouseDown`.
    override func becomeFirstResponder() -> Bool {
        if focus.arrivedWith == nil, NSApp.currentEvent?.type == .leftMouseDown {
            focus.arrivedWith = .pointer
        }
        focusRingType = focus.arrivedWith == .pointer ? .none : .default
        return super.becomeFirstResponder()
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        focus.arrivedWith = nil
    }

    func controlTextDidChange(_ notification: Notification) {
        if let url = AddressField.address(from: stringValue) { typed?(url) }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(insertNewline(_:)) || selector == #selector(cancelOperation(_:)),
              focus.givesTheKeyboardBack
        else { return false }
        window?.makeFirstResponder(nil)
        return true
    }
}
