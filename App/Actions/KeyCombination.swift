import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// A key and the modifiers held with it — ⌥⇧⌘V, or a bare ⎋. The keycode is stored and the name
/// derived, never the reverse: a stored name would go on reading ⌘C after a layout change.
struct KeyCombination: Hashable, Sendable {
    let key: CGKeyCode
    let modifiers: Modifiers

    /// fn is dropped from keys macOS reports it for by itself, so ⌥⌘→ does not read as fn⌥⌘→.
    init(key: CGKeyCode, modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = Self.fnByItself.contains(key) ? modifiers.subtracting(.function) : modifiers
    }

    private static let fnByItself = Set([
        kVK_LeftArrow, kVK_RightArrow, kVK_DownArrow, kVK_UpArrow,
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
        kVK_Home, kVK_End, kVK_PageUp, kVK_PageDown, kVK_ForwardDelete, kVK_Help,
    ].map { CGKeyCode($0) })

    /// A combination written the way a person says it. Nil where this keyboard has no such key.
    @MainActor
    init?(_ character: String, _ modifiers: Modifiers = []) {
        guard let key = KeyboardLayout.key(for: character) else { return nil }
        self.init(key: key, modifiers: modifiers)
    }

    /// Empty where the key has no name on this keyboard.
    @MainActor
    var symbols: String {
        KeyboardLayout.name(for: key).map { modifiers.symbols + $0 } ?? ""
    }

    /// The events that press this combination. Each modifier is its own event, with flags
    /// accumulating: ⌘Tab needs each modifier to arrive on its own. Modifiers go down in drawn
    /// order and come up in reverse, which leaves no flag set behind.
    var pressing: [Keystroke] {
        var flags = CGEventFlags()
        var events: [Keystroke] = []
        for modifier in modifiers.held {
            flags.formUnion(modifier.flag)
            events.append(Keystroke(key: modifier.key, isDown: true, flags: flags))
        }
        events.append(Keystroke(key: key, isDown: true, flags: flags))
        return events
    }

    var releasing: [Keystroke] {
        var flags = modifiers.held.reduce(into: CGEventFlags()) { $0.formUnion($1.flag) }
        var events = [Keystroke(key: key, isDown: false, flags: flags)]
        for modifier in modifiers.held.reversed() {
            flags.subtract(modifier.flag)
            events.append(Keystroke(key: modifier.key, isDown: false, flags: flags))
        }
        return events
    }

    /// The modifiers a combination may carry: the generic five, never a left or a right one.
    struct Modifiers: OptionSet, Hashable, Sendable {
        let rawValue: Int

        static let function = Modifiers(rawValue: 1 << 0)
        static let control = Modifiers(rawValue: 1 << 1)
        static let option = Modifiers(rawValue: 1 << 2)
        static let shift = Modifiers(rawValue: 1 << 3)
        static let command = Modifiers(rawValue: 1 << 4)

        static let all = Modifiers(Held.inOrder.map(\.modifier))

        var symbols: String { held.map(\.symbol).joined() }

        fileprivate var held: [Held] { Held.inOrder.filter { contains($0.modifier) } }
    }
}

extension KeyCombination.Modifiers {
    /// Keeps only the five a combination can carry; flags also report Caps Lock and the keypad.
    init(flags: CGEventFlags) {
        self.init(Held.inOrder.filter { flags.contains($0.flag) }.map(\.modifier))
    }
}

/// How one modifier is drawn, and which key stands for it: the left-hand one of each pair, read off
/// `KeyOrButton.ModifierKey` so the nine keys have one table.
private struct Held {
    let modifier: KeyCombination.Modifiers
    let symbol: String
    let modifierKey: KeyOrButton.ModifierKey

    var key: CGKeyCode { modifierKey.key }
    var flag: CGEventFlags { modifierKey.flag }

    static let inOrder = [
        Held(modifier: .function, symbol: "fn", modifierKey: .function),
        Held(modifier: .control, symbol: "⌃", modifierKey: .leftControl),
        Held(modifier: .option, symbol: "⌥", modifierKey: .leftOption),
        Held(modifier: .shift, symbol: "⇧", modifierKey: .leftShift),
        Held(modifier: .command, symbol: "⌘", modifierKey: .leftCommand),
    ]
}

extension KeyCombination {
    /// One catalog entry for the action list's heading and the sheet's row title.
    static let title = String(
        localized: "Keys",
        comment: "The keys an action presses: the heading over single-key actions such as Escape and Return in the action list, and the title of the row in a gesture's sheet holding the key combination recorder.")
}
