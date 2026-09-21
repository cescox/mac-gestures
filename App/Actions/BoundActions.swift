import CoreGraphics
import Foundation
import Observation
import enum Recognition.Direction
import enum Recognition.Gesture

/// What the user has bound to each gesture, and the one place that reads the bindings.
///
/// `status(of:)` answers per gesture whether a binding runs, so every reader agrees. A gesture
/// macOS has is left to macOS: the app's tap is listen-only and cannot stop the system's response.
@MainActor
@Observable
final class BoundActions {
    private let defaults: UserDefaults
    private let systemGestures: SystemGestures
    private var actions: [Gesture: Action]

    init(defaults: UserDefaults, systemGestures: SystemGestures) {
        self.defaults = defaults
        self.systemGestures = systemGestures
        actions = Self.load(from: defaults)
    }

    /// What the app will do about a bound gesture. Nil, for nothing bound, is not a case.
    enum Status: Equatable {
        /// The app runs this action when the gesture fires.
        case running(Action)
        /// Something is bound but macOS has the gesture, through this option, so nothing runs.
        case withheld(by: SystemGesture)

        var isWithheld: Bool {
            if case .withheld = self { true } else { false }
        }
    }

    /// The answer for a gesture: running, withheld, or nil for nothing bound.
    func status(of gesture: Gesture) -> Status? {
        guard let action = actions[gesture] else { return nil }
        if let owner = systemGestures.owner(of: gesture) {
            return .withheld(by: owner)
        }
        return .running(action)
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

    /// Finger counts with a running swipe, for which the event filter claims macOS's scroll.
    /// A tap claims nothing; it ends before macOS would scroll.
    var claimed: Set<Int> {
        Set(actions.keys.compactMap { gesture in
            guard gesture.kind == .swipe, case .running? = status(of: gesture) else { return nil }
            return gesture.fingers
        })
    }

    /// The name a person sees in `defaults read`, e.g. `action.global.3F.swipe.left`.
    ///
    /// The direction is `Direction`'s raw value, so a rename cannot change a stored key. The scope
    /// segment stays though only one scope exists: the format is hard to change later.
    static func key(for gesture: Gesture) -> String {
        switch gesture {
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
