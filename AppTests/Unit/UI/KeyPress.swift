import AppKit

extension NSEvent {
    /// Typed characters and a window only where they matter: a window walks its key view loop by
    /// the character Tab types, and `sendEvent` hands a key to the first responder of the window it
    /// names.
    @MainActor static func keyPress(
        _ code: CGKeyCode, typing characters: String = "", holding flags: ModifierFlags = [],
        in window: NSWindow? = nil
    ) -> NSEvent {
        keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: window?.windowNumber ?? 0, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
    }
}
