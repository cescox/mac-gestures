import AppKit
import SwiftUI

/// Takes a key combination by having it pressed at it. It arms itself only when just chosen: one
/// that appears with the sheet waits to be clicked, or the ⌘W meant to close it would be recorded.
/// Bare keys are recorded; a lone modifier is not. Focus is not listening: Space asks it to,
/// so Tab is not swallowed.
struct KeyCombinationRecorder: NSViewRepresentable {
    let combination: KeyCombination?

    /// Which input picked it, if it should take the keyboard on appearing; also where the keyboard
    /// goes after.
    let pickedWith: Input?

    let recorded: @MainActor (KeyCombination) -> Void

    func makeNSView(context: Context) -> RecordingField {
        RecordingField()
    }

    /// Handed over on every render, or the field would call a stale closure.
    func updateNSView(_ field: RecordingField, context: Context) {
        field.recorded = recorded
        field.combination = combination
        field.pickedWith = pickedWith
    }

    static let waiting = String(
        localized: "Press keys…",
        comment: "Shown in the key combination recorder while it is listening, in place of whatever it holds.")

    static let empty = String(
        localized: "Record Keys…",
        comment: "Shown in the key combination recorder when it holds nothing and is not listening. Clicking it makes it listen; the ellipsis says a further step follows.")

    /// Not `private`: a test pins what a screen reader is told.
    static func spoken(_ combination: KeyCombination?, listening: Bool) -> String {
        if listening {
            return String(localized: "Key combination, listening",
                          comment: "VoiceOver, for the key combination recorder waiting to be pressed.")
        }
        return combination.map {
            String(localized: "Key combination, \($0.spelled)",
                   comment: "VoiceOver, for the key combination recorder holding a combination. The value is the combination as symbols.")
        } ?? String(localized: "Key combination, empty",
                    comment: "VoiceOver, for the key combination recorder holding nothing and not listening. Clicking it makes it listen.")
    }
}

/// A field that takes keys instead of text. It rings whenever it has the keyboard, since while
/// listening every key is swallowed. It answers `performKeyEquivalent` too: AppKit offers a ⌘
/// combination to the menu bar first.
final class RecordingField: NSTextField {
    var recorded: ((KeyCombination) -> Void)?

    var combination: KeyCombination? {
        didSet { show() }
    }

    init() {
        super.init(frame: .zero)
        isEditable = false
        isSelectable = false
        bezelStyle = .roundedBezel
        alignment = .center
        show()
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// Wide enough for the widest combination and placeholder in any language, or the row grows
    /// when empty.
    static let width: CGFloat = {
        let field = RecordingField()
        let combinations = KeyboardLayout.legends.map { KeyCombination.Modifiers.all.spelled + $0 }
        return (combinations + [KeyCombinationRecorder.waiting, KeyCombinationRecorder.empty]).map {
            field.stringValue = $0
            return field.intrinsicContentSize.width
        }.max() ?? 0
    }()

    /// Says it is listening while it has the keyboard, over any held combination; one that held
    /// nothing says what to do next.
    private func show() {
        stringValue = listening ? "" : combination?.spelled ?? ""
        placeholderString = listening ? KeyCombinationRecorder.waiting : KeyCombinationRecorder.empty
        setAccessibilityLabel(KeyCombinationRecorder.spoken(combination, listening: listening))
    }

    /// Distinct from focus: set by being asked, cleared by a recording or the focus leaving.
    private var listening = false {
        didSet { show() }
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            listening = false
        }
        return resigned
    }

    /// Set on every render; taking the keyboard once keeps the next render from re-arming.
    var pickedWith: Input? {
        get { focus.asked }
        set { focus.asked = newValue }
    }

    /// The keyboard's whenever focus arrives, until a click or an arming says otherwise.
    private var focus = Focus()

    /// Accepting also puts it on Tab's path; disabled, it is off the path and refuses a click.
    override var acceptsFirstResponder: Bool { isEnabled }

    /// A click gives it the keyboard as for any text field: the window reads this on mouse-down and
    /// focuses the view first, and an uneditable field answers false by default.
    override var needsPanelToBecomeKey: Bool { true }

    /// A cell masks the ring only while its field editor is up, and this never edits. Not
    /// overriding `draw(_:)` keeps the bezel translucent.
    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: Self.corner, yRadius: Self.corner).fill()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let pickedWith { arm(pickedWith: pickedWith) }
    }

    /// Removed by the keypress that took the combination, it passes the focus on, or AppKit
    /// hands the keyboard to nothing. Read off the current event: a click removal leaves no
    /// ring.
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil, let window, window.firstResponder === self,
           NSApp.currentEvent?.type == .keyDown {
            window.selectKeyView(following: self)
        }
        super.viewWillMove(toWindow: newWindow)
    }

    func arm(pickedWith input: Input) {
        focus.asked = input
        guard let window, let input = focus.take() else { return }
        listen(in: window, focusArrivingWith: input)
    }

    /// The window has already focused it. A click that did not become focus asks nothing, or
    /// keys typed elsewhere would be taken.
    override func mouseDown(with event: NSEvent) {
        guard window?.firstResponder === self else { return }
        focus.arrivedWith = .pointer
        listening = true
    }

    /// Listening only once first responder: a window can refuse, and listening without it would
    /// take keys typed elsewhere.
    private func listen(in window: NSWindow, focusArrivingWith input: Input) {
        if window.makeFirstResponder(self) {
            focus.arrivedWith = input
            listening = true
        }
    }

    override func becomeFirstResponder() -> Bool {
        focus.arrivedWith = nil
        return super.becomeFirstResponder()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard listening else { return false }
        take(event)
        return true
    }

    /// Listening, every key is the combination, Tab and Escape included. Focused and idle,
    /// Space asks it to listen.
    override func keyDown(with event: NSEvent) {
        if listening {
            take(event)
        } else if event.charactersIgnoringModifiers == " ", let window {
            listen(in: window, focusArrivingWith: .keyboard)
        } else {
            super.keyDown(with: event)
        }
    }

    /// The bezel's corner; it does not report it, so re-check on a new macOS.
    private static let corner: CGFloat = 6

    /// Stops listening at once: while listening every combination is swallowed, ⌘Q included.
    private func take(_ event: NSEvent) {
        listening = false
        if focus.givesTheKeyboardBack { window?.makeFirstResponder(nil) }
        recorded?(KeyCombination(key: event.keyCode, modifiers: .init(event.modifierFlags)))
    }
}

extension KeyCombination.Modifiers {
    /// Keeps only the five modifiers a key combination can carry; `NSEvent` also reports Caps Lock
    /// and keypad.
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.function) { insert(.function) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.command) { insert(.command) }
    }
}
