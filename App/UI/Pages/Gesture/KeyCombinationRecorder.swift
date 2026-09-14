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
    let pickedWith: ActionPicker.Input?

    let recorded: @MainActor (KeyCombination) -> Void

    func makeNSView(context: Context) -> RecordingField {
        let field = RecordingField()
        field.recorded = { context.coordinator.recorded?($0) }
        return field
    }

    func updateNSView(_ field: RecordingField, context: Context) {
        context.coordinator.recorded = recorded
        field.combination = combination
        field.pickedWith = pickedWith
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Holds the closure apart from the view: the struct is rebuilt on every render, so a captured
    /// one would keep calling the render it was made in.
    @MainActor final class Coordinator {
        var recorded: (@MainActor (KeyCombination) -> Void)?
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

    var pickedWith: ActionPicker.Input?

    /// Once: arming again would take the keyboard back from where the person moved on, and the
    /// render after a recording would hide the combination just taken behind *Press keys…*.
    private var hasArmed = false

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

    /// Armed on landing in a window: a render is too early to be first responder in.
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

    func arm(pickedWith input: ActionPicker.Input) {
        guard !hasArmed, let window else { return }
        hasArmed = true
        listen(in: window, focusArrivingWith: input)
    }

    /// The window has already focused it. A click that did not become focus asks nothing, or
    /// keys typed elsewhere would be taken.
    override func mouseDown(with event: NSEvent) {
        guard window?.firstResponder === self else { return }
        focusArrivedWith = .pointer
        listening = true
    }

    /// Listening only once first responder: a window can refuse, and listening without it would
    /// take keys typed elsewhere.
    private func listen(in window: NSWindow, focusArrivingWith input: ActionPicker.Input) {
        if window.makeFirstResponder(self) {
            focusArrivedWith = input
            listening = true
        }
    }

    /// What the focus arrived with: how the keyboard arrived is how it is given back. A take after
    /// a click hands the focus back; after the keyboard it keeps it, so Tab moves on.
    private var focusArrivedWith = ActionPicker.Input.keyboard

    override func becomeFirstResponder() -> Bool {
        focusArrivedWith = .keyboard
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
        if focusArrivedWith == .pointer { window?.makeFirstResponder(nil) }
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
