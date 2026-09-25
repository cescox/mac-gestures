import CoreGraphics
import Foundation

/// How a bound action is written into the preferences and read back: one dictionary per gesture,
/// its `kind` one of `Action.Kind`'s raw values and the rest whatever that kind holds.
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
}
