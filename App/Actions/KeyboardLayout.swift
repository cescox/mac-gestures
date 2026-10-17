import Carbon.HIToolbox
import CoreGraphics

/// What the keys on this keyboard produce. Always the ASCII-capable layout, never the current one:
/// a keycode names a position, so ⌘C must mean copy on every keyboard. Read once per input source.
@MainActor
enum KeyboardLayout {
    /// Which keyboard is in force: says whether anything derived from it must be rebuilt.
    static var inForce: String { read().source }

    /// The key that types `character`, or nil. Matched unshifted: `c`, not `C`.
    static func key(for character: String) -> CGKeyCode? {
        read().keys[character]
    }

    /// What a key is called on a keycap, or nil for a keycode nothing produces.
    static func name(for key: CGKeyCode) -> String? {
        symbols[key] ?? read().characters[key].map(legend)
    }

    /// A typed character as a keycap shows it, upper-cased unless that makes two, as ß does.
    static func legend(_ character: String) -> String {
        let capital = character.uppercased()
        return capital.count == character.count ? capital : character
    }

    static var symbolKeys: [CGKeyCode] { Array(symbols.keys) }

    /// Keys macOS draws as a symbol. Function keys are here because `UCKeyTranslate` answers for
    /// them with a private-use scalar. Not localised: they are printed legends.
    private static let symbols: [CGKeyCode: String] = Dictionary(uniqueKeysWithValues: [
        (kVK_Escape, "⎋"), (kVK_Return, "↩"), (kVK_ANSI_KeypadEnter, "⌤"), (kVK_Tab, "⇥"),
        (kVK_Space, "␣"), (kVK_Delete, "⌫"), (kVK_ForwardDelete, "⌦"), (kVK_ANSI_KeypadClear, "⌧"),
        (kVK_LeftArrow, "←"), (kVK_RightArrow, "→"), (kVK_DownArrow, "↓"), (kVK_UpArrow, "↑"),
        (kVK_Home, "↖"), (kVK_End, "↘"), (kVK_PageUp, "⇞"), (kVK_PageDown, "⇟"),
        (kVK_F1, "F1"), (kVK_F2, "F2"), (kVK_F3, "F3"), (kVK_F4, "F4"), (kVK_F5, "F5"),
        (kVK_F6, "F6"), (kVK_F7, "F7"), (kVK_F8, "F8"), (kVK_F9, "F9"), (kVK_F10, "F10"),
        (kVK_F11, "F11"), (kVK_F12, "F12"), (kVK_F13, "F13"), (kVK_F14, "F14"), (kVK_F15, "F15"),
        (kVK_F16, "F16"), (kVK_F17, "F17"), (kVK_F18, "F18"), (kVK_F19, "F19"), (kVK_F20, "F20"),
    ].map { (CGKeyCode($0), $1) })

    private struct Keyboard {
        let source: String
        let characters: [CGKeyCode: String]
        let keys: [String: CGKeyCode]

        static let none = Keyboard(source: "", characters: [:], keys: [:])
    }

    private static var known = Keyboard.none

    private static func read() -> Keyboard {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
        else { return .none }

        let id = string(kTISPropertyInputSourceID, of: source) ?? ""
        if known.source == id, !id.isEmpty { return known }

        guard let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return .none
        }
        let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data

        var characters: [CGKeyCode: String] = [:]
        var keys: [String: CGKeyCode] = [:]
        for key in CGKeyCode(0)...CGKeyCode(127) {
            guard let character = translate(key, through: layout) else { continue }
            characters[key] = character
            // First wins, so a character on two keys is the ordinary key, not the keypad's.
            if keys[character] == nil { keys[character] = key }
        }

        known = Keyboard(source: id, characters: characters, keys: keys)
        return known
    }

    private static func string(_ property: CFString!, of source: TISInputSource) -> String? {
        TISGetInputSourceProperty(source, property)
            .map { Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String }
    }

    /// `deadKeyState` is passed in and out: a dead key types nothing alone, and reading that as
    /// "does nothing" would lose it.
    private static func translate(_ key: CGKeyCode, through layout: Data) -> String? {
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)

        let status = layout.withUnsafeBytes { bytes -> OSStatus in
            guard let header = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return OSStatus(paramErr)
            }
            return UCKeyTranslate(
                header, key, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState,
                characters.count, &length, &characters)
        }

        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }
}
