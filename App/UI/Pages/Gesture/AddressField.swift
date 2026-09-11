import AppKit
import SwiftUI

/// The field a URL action's address is typed into. It holds what was typed: an address binds only
/// once it parses, so reading it back would erase keystrokes before the scheme is finished. Focus
/// ring is the keyboard's: clicked in, only the caret shows; Tabbed to, it rings. Return and Escape
/// end editing. AppKit's field, because a SwiftUI one in a form draws as bare text.
struct AddressField: NSViewRepresentable {
    let address: String
    /// Which input picked the field, if it should take the keyboard on appearing.
    let pickedWith: ActionPicker.Input?
    let typed: @MainActor (URL) -> Void

    func makeNSView(context: Context) -> AddressTextField {
        let field = AddressTextField()
        field.stringValue = address
        field.pickedWith = pickedWith
        field.typed = { context.coordinator.typed?($0) }
        return field
    }

    func updateNSView(_ field: AddressTextField, context: Context) {
        context.coordinator.typed = typed
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Held apart: the representable is rebuilt every render, so a closure the field captured
    /// would call a stale one.
    @MainActor final class Coordinator {
        var typed: (@MainActor (URL) -> Void)?
    }

    /// An address is something with a scheme; binding a bare word would fire a URL that opens
    /// nothing.
    static func address(from text: String) -> URL? {
        guard let url = URL(string: text), url.scheme != nil else { return nil }
        return url
    }
}

final class AddressTextField: NSTextField, NSTextFieldDelegate {
    var typed: ((URL) -> Void)?

    var pickedWith: ActionPicker.Input?

    /// Cleared when editing ends, so a field returned to is read afresh: a click after a
    /// keyboard session shows no ring, and Tab after a click does.
    private var focusArrivedWith: ActionPicker.Input?

    /// Once: taking the keyboard on a later render would pull it from wherever the person moved on.
    private var hasTakenFocus = false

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

    /// Takes the keyboard on landing in a window: SwiftUI renders before placing, so a render is
    /// too early.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let pickedWith, !hasTakenFocus, let window else { return }
        hasTakenFocus = true
        focusArrivedWith = pickedWith
        window.makeFirstResponder(self)
    }

    /// The ring is decided as focus arrives, and the field editor copies it. A click is read
    /// from the event being handled: the window focuses a clicked field before `mouseDown`.
    override func becomeFirstResponder() -> Bool {
        if focusArrivedWith == nil, NSApp.currentEvent?.type == .leftMouseDown {
            focusArrivedWith = .pointer
        }
        focusRingType = focusArrivedWith == .pointer ? .none : .default
        return super.becomeFirstResponder()
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        focusArrivedWith = nil
    }

    func controlTextDidChange(_ notification: Notification) {
        if let url = AddressField.address(from: stringValue) { typed?(url) }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(insertNewline(_:)) || selector == #selector(cancelOperation(_:)),
              focusArrivedWith == .pointer
        else { return false }
        window?.makeFirstResponder(nil)
        return true
    }
}
