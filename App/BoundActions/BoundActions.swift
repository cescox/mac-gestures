import Foundation
import Observation
import struct Recognition.Gesture
import struct Trackpads.Claims

/// What the user has bound to each gesture, and the one place that reads the bindings: what runs,
/// and what the event filter takes.
///
/// Every reason a binding does not run is answered per gesture by `status(of:)`, so a row, the
/// sidebar's mark, the filter and the runner cannot disagree. A gesture macOS has is left to macOS:
/// the app's tap is listen-only and cannot stop the system's response, so acting too would do two
/// things. The watcher is asked on every call, because the setting moves under a person.
///
/// A binding whose app is gone still runs: whether the app is there is a fact about the disk that
/// observation cannot see, and under the sandbox a file chosen earlier can read as absent while it
/// still opens. One key per gesture, so a mapping from a version that knew a kind this one does not
/// reads as nothing bound and leaves its neighbours alone. It stores and answers; `ActionRunner`
/// runs.
@MainActor
@Observable
final class BoundActions {
    private let defaults: UserDefaults
    private let systemOptions: SystemOptions
    private var actions: [Gesture: Action]

    /// Whether the Multiple taps switch is on, read on every ask: with it off the engine fires a
    /// count of one, so a binding on a deeper tap is kept and never runs.
    private let isMultiTapOn: @MainActor () -> Bool

    init(
        defaults: UserDefaults, systemOptions: SystemOptions,
        isMultiTapOn: @escaping @MainActor () -> Bool
    ) {
        self.defaults = defaults
        self.systemOptions = systemOptions
        self.isMultiTapOn = isMultiTapOn
        actions = Self.load(from: defaults)
    }

    /// What the app will do about a bound gesture. Nil, for nothing bound, is not a case.
    enum Status: Equatable {
        /// The app runs this action when the gesture fires.
        case running(Action)
        /// Something is bound but another has the gesture, so nothing runs.
        case withheld(by: Owner)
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

    /// Who has a gesture whose binding does not run.
    enum Owner: Equatable {
        /// macOS acts on it itself, through this option.
        case macOS(SystemOption)
        /// Middle Drag is on for its finger count, and a moving hand is the drag.
        case middleDrag
    }

    /// Who has a gesture instead of whatever is bound to it, bound or not: what its row says.
    /// macOS before Middle Drag.
    func owner(of gesture: Gesture) -> Owner? {
        if let option = systemOptions.owner(of: gesture) { return .macOS(option) }
        if case .swipe = gesture.kind, isMiddleDragOn(fingers: gesture.fingers) { return .middleDrag }
        return nil
    }

    /// The answer for a gesture, or nil for nothing bound. Hidden before withheld: a gesture the
    /// engine never fires is withheld from nobody.
    func status(of gesture: Gesture) -> Status? {
        guard let action = actions[gesture] else { return nil }
        if isHidden(gesture) { return .hidden }
        if let owner = owner(of: gesture) { return .withheld(by: owner) }
        return .running(action)
    }

    private func isMiddleDragOn(fingers: Int) -> Bool {
        status(of: .move(fingers: fingers))?.isRunning == true
    }

    /// Every offered gesture whose binding runs, in the order the pages list them.
    var running: [Gesture] {
        OfferedGestures.all.filter { status(of: $0)?.isRunning == true }
    }

    /// Whether the switch has taken the gesture's row off its page, read from the same boxes the
    /// page draws.
    private func isHidden(_ gesture: Gesture) -> Bool {
        OfferedGestures.boxes(fingers: gesture.fingers).contains {
            $0.gestures.contains(gesture) && !$0.shown(isMultiTapOn: isMultiTapOn()).contains(gesture)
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

    /// What the event filter takes from macOS: the presses of each count a click runs on, the
    /// scrolls of each count a swipe runs on, and both on a count with Middle Drag on. Taken as one
    /// value, so the filter never holds one kind's new counts beside the other's old ones.
    var claims: Claims {
        var claims = Claims()
        for gesture in running {
            switch gesture.kind {
            case .click: claims.presses.insert(gesture.fingers)
            case .swipe: claims.scrolls.insert(gesture.fingers)
            case .move:
                claims.presses.insert(gesture.fingers)
                claims.scrolls.insert(gesture.fingers)
            case .tap: break
            }
        }
        return claims
    }
}
