import Recognition

/// Runs the action bound to each fired gesture, or hands a withheld gesture to the log.
///
/// The posting is a seam a test replaces; `withheld` is a closure because nothing under `Actions/`
/// imports the log. The Accessibility permission is not checked here: `Listening` creates no tap
/// without it, so no event reaches this unless actions can run.
@MainActor
final class ActionRunner {
    private let boundActions: BoundActions
    /// The one door out of the app.
    private let posting: Posting
    /// Told of a bound gesture left to macOS, which option has it, and when.
    private let withheld: (Gesture, SystemOption, Instant) -> Void

    init(
        boundActions: BoundActions,
        posting: Posting,
        withheld: @escaping (Gesture, SystemOption, Instant) -> Void
    ) {
        self.boundActions = boundActions
        self.posting = posting
        self.withheld = withheld
    }

    /// Runs what the event calls for. A tap is not a gesture yet, and running on it would run twice
    /// for every double tap; `clicked` runs on the `fired` right behind it.
    func heard(_ event: GestureEvent) {
        switch event {
        case .tapped, .strayed, .clicked: return
        case let .fired(gesture, at): fired(gesture, at: at)
        case .began, .moved, .ended:
            // A move is never offered, so nothing is bound to one.
            return
        }
    }

    /// Runs what is bound to a fired gesture. Withheld is said only of a gesture that had something
    /// to run: a line for every tap made while *Look up* is on would bury the one that explains a
    /// silent tap.
    private func fired(_ gesture: Gesture, at instant: Instant) {
        switch boundActions.status(of: gesture) {
        case let .running(action)?: run(action)
        case let .withheld(by: owner)?: withheld(gesture, owner, instant)
        case nil, .hidden?: return
        }
    }

    /// Sends what the action does once.
    private func run(_ action: Action) {
        switch action {
        case let .press(keyOrButton):
            posting.press(keyOrButton)
            posting.release(keyOrButton)
        case let .launch(.app(url)): posting.openApp(at: url)
        case let .launch(.webAddress(url)): posting.open(url)
        case let .launch(.shortcut(name)): posting.runShortcut(named: name)
        }
    }
}
