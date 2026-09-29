import CoreGraphics
import Foundation

/// What a gesture does when it fires. Each case asks macOS for a different thing.
/// A preset like *Copy* is not a case: it stores `.keyCombination` holding ⌘C, so the library can
/// change without anything stored going stale.
enum Action: Hashable, Sendable {
    case keyCombination(KeyCombination)
    /// A modifier key pressed and released on its own, e.g. a dictation hotkey.
    case modifier(ModifierKey)
    /// Play, skip or mute: a system-defined event, not a keystroke.
    case mediaKey(MediaKey)
    /// The button no trackpad has and no keyboard can send.
    case middleClick
    /// One of the person's own Shortcuts, by the name their library gives it.
    case runShortcut(name: String)
    /// An application, by where it sits on disk.
    case openApp(URL)
    /// A web address, in whatever the person has set as their browser.
    case openURL(URL)

    /// Which kind of action it is, without what it holds. The raw values are the stored format:
    /// renaming a case without keeping its raw value orphans everything bound as that kind.
    enum Kind: String, CaseIterable, Hashable, Sendable {
        case keyCombination, modifier, mediaKey, middleClick, runShortcut, openApp, openURL
    }

    var kind: Kind {
        switch self {
        case .keyCombination: .keyCombination
        case .modifier: .modifier
        case .mediaKey: .mediaKey
        case .middleClick: .middleClick
        case .runShortcut: .runShortcut
        case .openApp: .openApp
        case .openURL: .openURL
        }
    }

    /// A modifier key used alone as the whole action.
    ///
    /// Not a `KeyCombination` with no key: `NSEvent.modifierFlags` cannot say which Command it was,
    /// and the side matters.
    enum ModifierKey: String, CaseIterable, Hashable, Sendable {
        case function
        case leftControl, rightControl
        case leftOption, rightOption
        case leftShift, rightShift
        case leftCommand, rightCommand

        var name: String {
            switch self {
            case .function:
                String(localized: "Fn", comment: "The Fn modifier key, offered as an action on its own.")
            case .leftControl:
                String(localized: "Left Control", comment: "The left-hand Control key, offered as an action on its own.")
            case .rightControl:
                String(localized: "Right Control", comment: "The right-hand Control key, offered as an action on its own.")
            case .leftOption:
                String(localized: "Left Option", comment: "The left-hand Option key, offered as an action on its own.")
            case .rightOption:
                String(localized: "Right Option", comment: "The right-hand Option key, offered as an action on its own.")
            case .leftShift:
                String(localized: "Left Shift", comment: "The left-hand Shift key, offered as an action on its own.")
            case .rightShift:
                String(localized: "Right Shift", comment: "The right-hand Shift key, offered as an action on its own.")
            case .leftCommand:
                String(localized: "Left Command", comment: "The left-hand Command key, offered as an action on its own.")
            case .rightCommand:
                String(localized: "Right Command", comment: "The right-hand Command key, offered as an action on its own.")
            }
        }

        /// The glyph on the key — ⌘ for either Command. The side is the name's to say.
        var symbol: String { KeyCombination.Modifiers(flags: flag).symbols }

        /// The flag rides the key-down and is gone on key-up, which is how another process sees a
        /// hold.
        var keystrokes: [Keystroke] {
            [Keystroke(key: key, isDown: true, flags: flag),
             Keystroke(key: key, isDown: false, flags: [])]
        }

        /// Also read by `KeyCombination`, which presses the left-hand key of each pair.
        var key: CGKeyCode {
            switch self {
            case .function: 63
            case .leftControl: 59
            case .rightControl: 62
            case .leftOption: 58
            case .rightOption: 61
            case .leftShift: 56
            case .rightShift: 60
            case .leftCommand: 55
            case .rightCommand: 54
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
        case playPause, nextTrack, previousTrack, mute

        var name: String {
            switch self {
            case .playPause:
                String(localized: "Play / Pause", comment: "Action: the play-pause key.")
            case .nextTrack:
                String(localized: "Next Track", comment: "Action: the skip-forward key.")
            case .previousTrack:
                String(localized: "Previous Track", comment: "Action: the skip-back key.")
            case .mute:
                String(localized: "Mute", comment: "Action: the mute key.")
            }
        }

        /// The glyph on the key, where macOS draws one. Mute's key carries no symbol of its own.
        var symbol: String? {
            switch self {
            case .playPause: "⏯"
            case .nextTrack: "⏭"
            case .previousTrack: "⏮"
            case .mute: nil
            }
        }

        /// The NX type macOS knows the key by; it is the whole payload of the event.
        var type: Int32 {
            switch self {
            case .playPause: 16
            case .nextTrack: 17
            case .previousTrack: 18
            case .mute: 7
            }
        }
    }
}
