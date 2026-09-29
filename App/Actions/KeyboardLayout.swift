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
    private static let symbols: [CGKeyCode: String] = [
        53: "⎋", 36: "↩", 76: "⌤", 48: "⇥", 49: "␣", 51: "⌫", 117: "⌦", 71: "⌧",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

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
