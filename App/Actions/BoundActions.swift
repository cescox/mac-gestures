import Foundation
import Observation
import enum Recognition.Gesture

/// What the user has bound to each gesture, and the one place that reads the bindings.
///
/// `status(of:)` answers per gesture whether a binding runs, so every reader agrees. A gesture
/// macOS has is left to macOS: the app's tap is listen-only and cannot stop the system's response.
@MainActor
@Observable
final class BoundActions {
    private let defaults: UserDefaults
    private let systemOptions: SystemOptions
    private var actions: [Gesture: Action]

    /// Told by the settings store whenever it moves. With the switch off the engine fires a count
    /// of one, so a binding on a deeper tap is kept and never runs.
    var isMultiTapOn: Bool

    init(defaults: UserDefaults, systemOptions: SystemOptions, isMultiTapOn: Bool) {
        self.defaults = defaults
        self.systemOptions = systemOptions
        self.isMultiTapOn = isMultiTapOn
        actions = Self.load(from: defaults)
    }

    /// What the app will do about a bound gesture. Nil, for nothing bound, is not a case.
    enum Status: Equatable {
        /// The app runs this action when the gesture fires.
        case running(Action)
        /// Something is bound but macOS has the gesture, through this option, so nothing runs.
        case withheld(by: SystemOption)
        /// Something is bound on a row the Multiple taps switch has taken off the page. Kept, and
        /// running again once the switch is back on.
        case hidden

        var isRunning: Bool {
            if case .running = self { true } else { false }
        }

        var isWithheld: Bool {
            if case .withheld = self { true } else { false }
        }
    }

    /// The answer for a gesture, or nil for nothing bound. Hidden before withheld: a gesture the
    /// engine never fires is withheld from nobody.
    func status(of gesture: Gesture) -> Status? {
        guard let action = actions[gesture] else { return nil }
        if isHidden(gesture) { return .hidden }
        if let owner = systemOptions.owner(of: gesture) {
            return .withheld(by: owner)
        }
        return .running(action)
    }

    /// Whether the switch has taken the gesture's row off its page, read from the same boxes the
    /// page draws.
    private func isHidden(_ gesture: Gesture) -> Bool {
        OfferedGestures.boxes(fingers: gesture.fingers).contains {
            $0.gestures.contains(gesture) && !$0.shown(isMultiTapOn: isMultiTapOn).contains(gesture)
        }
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

    /// Finger counts with a running click, for which the app claims macOS's press.
    var claimedClicks: Set<Int> { claimed(by: .click) }

    /// Finger counts with a running swipe, for which the event filter claims macOS's scroll.
    /// A tap claims nothing; it ends before macOS would scroll.
    var claimedScrolls: Set<Int> { claimed(by: .swipe) }

    private func claimed(by kind: Gesture.Kind) -> Set<Int> {
        Set(actions.keys.compactMap { gesture in
            guard gesture.kind == kind, case .running? = status(of: gesture) else { return nil }
            return gesture.fingers
        })
    }
}
