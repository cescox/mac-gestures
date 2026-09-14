import Foundation
import Recognition

/// Told every outcome the engine reaches, asks what is bound and performs it. A gesture macOS has
/// is left to macOS: the app's tap is listen-only, so acting too would do two things.
/// Checks no permission: `Listening` creates no tap until Accessibility is held.
@MainActor
final class Performer {
    private let bound: (Gesture) -> Action?
    private let owner: (Gesture) -> SystemGesture?
    private let post: ([Keystroke]) -> Void
    private let postMediaKey: (Action.MediaKey) -> Void
    private let clickMiddle: () -> Void
    private let open: (URL) -> Void
    private let runShortcut: (String) -> Void
    /// Told of a bound gesture left to macOS, which option has it, and when.
    private let withheld: (Gesture, SystemGesture, Instant) -> Void

    init(
        bound: @escaping (Gesture) -> Action?,
        owner: @escaping (Gesture) -> SystemGesture?,
        post: @escaping ([Keystroke]) -> Void,
        postMediaKey: @escaping (Action.MediaKey) -> Void,
        clickMiddle: @escaping () -> Void,
        open: @escaping (URL) -> Void,
        runShortcut: @escaping (String) -> Void,
        withheld: @escaping (Gesture, SystemGesture, Instant) -> Void
    ) {
        self.bound = bound
        self.owner = owner
        self.post = post
        self.postMediaKey = postMediaKey
        self.clickMiddle = clickMiddle
        self.open = open
        self.runShortcut = runShortcut
        self.withheld = withheld
    }

    /// Only a fired gesture acts; one with nothing bound is discarded. Withheld is reported only
    /// for a gesture that had something to run, so a line per silent tap does not bury the one that
    /// explains.
    func heard(_ outcome: Outcome) {
        guard case let .gesture(gesture, at) = outcome, let action = bound(gesture) else { return }
        if let owner = owner(gesture) {
            withheld(gesture, owner, at)
            return
        }
        perform(action)
    }

    func perform(_ action: Action) {
        switch action {
        case let .keyCombination(combination): post(combination.keystrokes)
        case let .modifier(modifier): post(modifier.keystrokes)
        case let .mediaKey(mediaKey): postMediaKey(mediaKey)
        case .middleClick: clickMiddle()
        case let .runShortcut(name): runShortcut(name)
        case let .openApp(url): open(url)
        case let .openURL(url): open(url)
        }
    }
}
