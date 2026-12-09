import Carbon.HIToolbox
import CoreGraphics
import IOKit.hidsystem

/// A key or a button the app holds down and lets go. A value rather than a `CGEvent`, so a test can
/// read back what was pressed without anything reaching a real Mac.
enum KeyOrButton: Hashable, Sendable {
    /// A key with its modifiers, each modifier its own event.
    case keyCombination(KeyCombination)
    /// One modifier key on its own, the side it is on included.
    case modifier(ModifierKey)
    /// Play, skip or mute — a system-defined event rather than a keystroke.
    case mediaKey(MediaKey)
    /// The button no trackpad has and no keyboard can send.
    case middleButton

    /// A modifier key used alone as the whole action. Its own case because the side matters here —
    /// a right Option is a key with its own keycode — and a key combination's modifiers cannot say
    /// it.
    enum ModifierKey: String, CaseIterable, Hashable, Sendable {
        case function
        case leftControl, rightControl
        case leftOption, rightOption
        case leftShift, rightShift
        case leftCommand, rightCommand

        /// The glyph on the key — ⌘ for either Command. The side is the name's to say.
        var symbol: String { KeyCombination.Modifiers(flags: flag).symbols }

        /// The key going down, carrying its flag.
        var pressing: Keystroke { Keystroke(key: key, isDown: true, flags: flag) }

        /// The key coming up with no flag.
        var releasing: Keystroke { Keystroke(key: key, isDown: false, flags: []) }

        /// The key macOS gives it. `KeyCombination` reads it too, so this is the one table of them.
        var key: CGKeyCode {
            switch self {
            case .function: CGKeyCode(kVK_Function)
            case .leftControl: CGKeyCode(kVK_Control)
            case .rightControl: CGKeyCode(kVK_RightControl)
            case .leftOption: CGKeyCode(kVK_Option)
            case .rightOption: CGKeyCode(kVK_RightOption)
            case .leftShift: CGKeyCode(kVK_Shift)
            case .rightShift: CGKeyCode(kVK_RightShift)
            case .leftCommand: CGKeyCode(kVK_Command)
            case .rightCommand: CGKeyCode(kVK_RightCommand)
            }
        }

        var flag: CGEventFlags {
            switch self {
            case .function: .maskSecondaryFn
            case .leftControl, .rightControl: .maskControl
            case .leftOption, .rightOption: .maskAlternate
            case .leftShift, .rightShift: .maskShift
            case .leftCommand, .rightCommand: .maskCommand
            }
        }
    }

    /// A key from the row above the numbers. Not a `KeyCombination`: these travel as system-defined
    /// events carrying an NX type, not keystrokes carrying a keycode.
    enum MediaKey: String, CaseIterable, Hashable, Sendable {
        case playPause, nextTrack, previousTrack, volumeUp, volumeDown, mute

        /// The glyph on the key, where macOS draws one. The volume and mute keys carry no symbol of
        /// their own.
        var symbol: String? {
            switch self {
            case .playPause: "⏯"
            case .nextTrack: "⏭"
            case .previousTrack: "⏮"
            case .volumeUp, .volumeDown, .mute: nil
            }
        }

        /// The NX key type macOS knows the key by, which is the whole payload of the event.
        var keyType: Int32 {
            switch self {
            case .playPause: NX_KEYTYPE_PLAY
            case .nextTrack: NX_KEYTYPE_NEXT
            case .previousTrack: NX_KEYTYPE_PREVIOUS
            case .volumeUp: NX_KEYTYPE_SOUND_UP
            case .volumeDown: NX_KEYTYPE_SOUND_DOWN
            case .mute: NX_KEYTYPE_MUTE
            }
        }
    }
}
