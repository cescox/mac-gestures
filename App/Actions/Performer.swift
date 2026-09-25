import Recognition

/// Told every outcome the engine reaches, asks the store what to do and hands the action out of the
/// app. Only a fired gesture acts, never a tap or a refusal. Checks no permission: `Listening`
/// creates no tap until Accessibility is held.
@MainActor
final class Performer {
    private let boundActions: BoundActions
    private let perform: (Action) -> Void
    /// Told of a bound gesture left to macOS, which option has it, and when.
    private let withheld: (Gesture, SystemGesture, Instant) -> Void

    init(
        boundActions: BoundActions,
        perform: @escaping (Action) -> Void,
        withheld: @escaping (Gesture, SystemGesture, Instant) -> Void
    ) {
        self.boundActions = boundActions
        self.perform = perform
        self.withheld = withheld
    }

    /// Only a fired gesture acts; one with nothing bound is discarded. Withheld is reported only
    /// for a gesture that had something to run, so a line per silent tap does not bury the one that
    /// explains.
    func heard(_ outcome: Outcome) {
        guard case let .fired(gesture, at) = outcome else { return }
        switch boundActions.status(of: gesture) {
        case nil, .hidden: return
        case let .withheld(by: owner): withheld(gesture, owner, at)
        case let .running(action): perform(action)
        }
    }
}
