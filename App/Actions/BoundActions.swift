import CoreGraphics
import Foundation
import Observation
import enum Recognition.Gesture

/// What the user has bound to each gesture. It stores and does not fire: `Performer` asks it.
///
/// One key per gesture, so a mapping written by a version that knew a kind this one does not
/// reads as nothing bound and leaves its neighbours alone.
@MainActor
@Observable
final class BoundActions {
    private let defaults: UserDefaults
    private var actions: [Gesture: Action]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        actions = Self.load(from: defaults)
    }

    /// What is bound to a gesture, and how it is changed.
    subscript(gesture: Gesture) -> Action? {
        get { actions[gesture] }
        set {
            guard newValue != actions[gesture] else { return }
            actions[gesture] = newValue
            if let newValue {
                defaults.set(Self.stored(newValue), forKey: Self.key(for: gesture))
            } else {
                defaults.removeObject(forKey: Self.key(for: gesture))
            }
        }
    }

    /// The name a person sees in `defaults read`: `action.global.3F.tap.2` is three fingers
    /// tapped twice.
    ///
    /// The scope segment stays though only one scope exists: the format is hard to change later.
    static func key(for gesture: Gesture) -> String {
        switch gesture {
        case let .taps(fingers, count): "action.global.\(fingers)F.tap.\(count)"
        }
    }

    /// Every gesture the product offers, read one key at a time. Absent is the only spelling of
    /// *not bound*.
    static func load(from defaults: UserDefaults) -> [Gesture: Action] {
        var loaded: [Gesture: Action] = [:]
        for fingers in OfferedGestures.fingerCounts {
            for count in OfferedGestures.tapCounts {
                let gesture = Gesture.taps(fingers: fingers, count: count)
                if let stored = defaults.dictionary(forKey: key(for: gesture)),
                   let action = action(from: stored) {
                    loaded[gesture] = action
                }
            }
        }
        return loaded
    }

    // MARK: - The stored shape

    private enum Field {
        static let kind = "kind"
        static let key = "key"
        static let modifiers = "modifiers"
        static let modifier = "modifier"
        static let mediaKey = "mediaKey"
        static let name = "name"
        static let url = "url"
    }

    private enum Kind {
        static let keyCombination = "keyCombination"
        static let modifier = "modifier"
        static let mediaKey = "mediaKey"
        static let middleClick = "middleClick"
        static let runShortcut = "runShortcut"
        static let openApp = "openApp"
        static let openURL = "openURL"
    }

    static func stored(_ action: Action) -> [String: Any] {
        switch action {
        case let .keyCombination(combination):
            [Field.kind: Kind.keyCombination,
             Field.key: Int(combination.key),
             Field.modifiers: combination.modifiers.rawValue]
        case let .modifier(modifier):
            [Field.kind: Kind.modifier, Field.modifier: modifier.rawValue]
        case let .mediaKey(mediaKey):
            [Field.kind: Kind.mediaKey, Field.mediaKey: mediaKey.rawValue]
        case .middleClick:
            [Field.kind: Kind.middleClick]
        case let .runShortcut(name):
            [Field.kind: Kind.runShortcut, Field.name: name]
        case let .openApp(url):
            [Field.kind: Kind.openApp, Field.url: url.absoluteString]
        case let .openURL(url):
            [Field.kind: Kind.openURL, Field.url: url.absoluteString]
        }
    }

    /// Anything that does not read back whole is nothing bound, and leaves its neighbours alone.
    static func action(from stored: [String: Any]) -> Action? {
        switch stored[Field.kind] as? String {
        case Kind.keyCombination:
            guard let key = stored[Field.key] as? Int, let modifiers = stored[Field.modifiers] as? Int
            else { return nil }
            return .keyCombination(KeyCombination(
                key: CGKeyCode(truncatingIfNeeded: key),
                modifiers: KeyCombination.Modifiers(rawValue: modifiers)))
        case Kind.modifier:
            return (stored[Field.modifier] as? String)
                .flatMap(Action.ModifierKey.init(rawValue:)).map(Action.modifier)
        case Kind.mediaKey:
            return (stored[Field.mediaKey] as? String)
                .flatMap(Action.MediaKey.init(rawValue:)).map(Action.mediaKey)
        case Kind.middleClick:
            return .middleClick
        case Kind.runShortcut:
            return (stored[Field.name] as? String).map(Action.runShortcut)
        case Kind.openApp:
            return (stored[Field.url] as? String).flatMap(URL.init(string:)).map(Action.openApp)
        case Kind.openURL:
            return (stored[Field.url] as? String).flatMap(URL.init(string:)).map(Action.openURL)
        default:
            return nil
        }
    }
}
