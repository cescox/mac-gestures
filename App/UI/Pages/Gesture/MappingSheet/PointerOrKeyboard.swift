import AppKit

/// Which of the two a person did something with.
enum PointerOrKeyboard {
    case pointer, keyboard

    /// What made the event being handled, or nil if neither a key nor a click. A control's action
    /// runs inside the event that pressed it, and so do its effects (focus, removal), so this says
    /// how the press was made. Key and button count on both down and up.
    @MainActor static var current: PointerOrKeyboard? {
        switch NSApp.currentEvent?.type {
        case .keyDown, .keyUp:
            .keyboard
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
            .pointer
        default:
            nil
        }
    }
}
