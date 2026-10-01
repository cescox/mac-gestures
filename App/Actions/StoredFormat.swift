import CoreGraphics
import Foundation
import enum Recognition.Direction
import enum Recognition.Gesture

/// How bound actions are written into the preferences and read back: a key per gesture, holding one
/// dictionary whose `kind` is one of `Action.Kind`'s raw values.
extension BoundActions {
    /// The fields an entry may carry. Only `kind` is on every entry.
    private enum Field {
        static let kind = "kind"
        static let key = "key"
        static let modifiers = "modifiers"
        static let modifier = "modifier"
        static let mediaKey = "mediaKey"
        static let name = "name"
        static let url = "url"
    }

    static func stored(_ action: Action) -> [String: Any] {
        var stored: [String: Any] = [Field.kind: action.kind.rawValue]
        switch action {
        case let .keyCombination(combination):
            stored[Field.key] = Int(combination.key)
            stored[Field.modifiers] = combination.modifiers.rawValue
        case let .modifier(modifier):
            stored[Field.modifier] = modifier.rawValue
        case let .mediaKey(mediaKey):
            stored[Field.mediaKey] = mediaKey.rawValue
        case .middleClick:
            break
        case let .runShortcut(name):
            stored[Field.name] = name
        case let .openApp(url), let .openURL(url):
            stored[Field.url] = url.absoluteString
        }
        return stored
    }

    /// Anything that does not read back whole is nothing bound, and leaves its neighbours alone.
    static func action(from stored: [String: Any]) -> Action? {
        guard let kind = (stored[Field.kind] as? String).flatMap(Action.Kind.init(rawValue:))
        else { return nil }
        switch kind {
        case .keyCombination:
            guard let key = stored[Field.key] as? Int, let modifiers = stored[Field.modifiers] as? Int
            else { return nil }
            return .keyCombination(KeyCombination(
                key: CGKeyCode(truncatingIfNeeded: key),
                modifiers: KeyCombination.Modifiers(rawValue: modifiers)))
        case .modifier:
            return (stored[Field.modifier] as? String)
                .flatMap(Action.ModifierKey.init(rawValue:)).map(Action.modifier)
        case .mediaKey:
            return (stored[Field.mediaKey] as? String)
                .flatMap(Action.MediaKey.init(rawValue:)).map(Action.mediaKey)
        case .middleClick:
            return .middleClick
        case .runShortcut:
            return (stored[Field.name] as? String).map(Action.runShortcut)
        case .openApp:
            return (stored[Field.url] as? String).flatMap(URL.init(string:)).map(Action.openApp)
        case .openURL:
            return (stored[Field.url] as? String).flatMap(URL.init(string:)).map(Action.openURL)
        }
    }

    /// The name a person sees in `defaults read`: `action.global.3F.tap.2`,
    /// `action.global.3F.swipe.left`, `action.global.3F.click` — scope, finger count, kind, then
    /// what tells that kind's gestures apart. The direction is `Direction`'s raw value, so a stored
    /// key cannot follow a rename. The scope segment is carried though global is the only scope:
    /// the stored format is the painful half to change if another arrives.
    static func key(for gesture: Gesture) -> String {
        switch gesture {
        case let .click(fingers): "action.global.\(fingers)F.click"
        case let .taps(fingers, count): "action.global.\(fingers)F.tap.\(count)"
        case let .swipe(fingers, direction): "action.global.\(fingers)F.swipe.\(direction.rawValue)"
        }
    }

    /// Every gesture the product offers, read one key at a time. Absent is the only spelling of
    /// *not bound*.
    static func load(from defaults: UserDefaults) -> [Gesture: Action] {
        var loaded: [Gesture: Action] = [:]
        for gesture in OfferedGestures.all {
            if let stored = defaults.dictionary(forKey: key(for: gesture)),
               let action = action(from: stored) {
                loaded[gesture] = action
            }
        }
        return loaded
    }
}
