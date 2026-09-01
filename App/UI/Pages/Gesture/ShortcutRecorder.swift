import AppKit
import SwiftUI

/// The control that takes a key combination by having it pressed at it. Arms itself only when it
/// appears because somebody asked: one appearing because the window opened on a bound row waits to
/// be clicked, or the next ⌘W would be recorded, not obeyed. Bare keys, Return and Escape included,
/// are recorded; a lone modifier is its own picker entry.
struct ShortcutRecorder: NSViewRepresentable {
    let combination: KeyCombination?

    let armsOnAppear: Bool

    let recorded: @MainActor (KeyCombination) -> Void

    func makeNSView(context: Context) -> RecordingButton {
        let button = RecordingButton()
        button.bezelStyle = .rounded
        button.setButtonType(.momentaryPushIn)
        button.recorded = { context.coordinator.recorded?($0) }
        return button
    }

    func updateNSView(_ nsView: RecordingButton, context: Context) {
        context.coordinator.recorded = recorded
        nsView.title = combination?.spelled ?? Self.waiting
        nsView.setAccessibilityLabel(Self.spoken(combination))
        if armsOnAppear { nsView.arm() }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Holds the closure apart from the view: the struct is rebuilt on every render, so a captured
    /// one would keep calling the render it was made in.
    @MainActor final class Coordinator {
        var recorded: (@MainActor (KeyCombination) -> Void)?
    }

    private static let waiting = String(
        localized: "Press keys…",
        comment: "Shown in the shortcut recorder while it is listening and nothing has been pressed.")

    /// Said in words: the combination is drawn as symbols a screen reader cannot say.
    private static func spoken(_ combination: KeyCombination?) -> String {
        combination.map {
            String(localized: "Shortcut, \($0.spelled)",
                   comment: "VoiceOver, for the shortcut recorder holding a combination. The value is the combination as symbols.")
        } ?? String(localized: "Shortcut, listening",
                    comment: "VoiceOver, for the shortcut recorder waiting to be pressed.")
    }
}

/// A button that answers keys instead of clicks. Takes `performKeyEquivalent` as well as `keyDown`:
/// ⌘ combinations go to the menu bar first, so ⌘Q would quit the app instead of being recorded.
final class RecordingButton: NSButton {
    var recorded: ((KeyCombination) -> Void)?

    /// Once only: a render happens on any change to the page, and retaking focus each time would
    /// pull it out of whatever the person moved on to.
    private var hasArmed = false

    override var acceptsFirstResponder: Bool { true }

    /// Asked again on each render until the view is in a window to be first responder in.
    func arm() {
        guard !hasArmed, let window else { return }
        hasArmed = true
        window.makeFirstResponder(self)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else { return false }
        take(event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        take(event)
    }

    /// Tab and Escape are recorded, not obeyed. The keyboard is given up afterwards: holding it
    /// swallows every combination in the window, ⌘Q included.
    private func take(_ event: NSEvent) {
        recorded?(KeyCombination(key: event.keyCode, modifiers: .init(event.modifierFlags)))
        window?.makeFirstResponder(nil)
    }
}

extension KeyCombination.Modifiers {
    /// Keeps only the five modifiers a shortcut can carry; `NSEvent` also reports Caps Lock and
    /// keypad.
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.function) { insert(.function) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.command) { insert(.command) }
    }
}
