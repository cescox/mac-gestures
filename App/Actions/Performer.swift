import Foundation
import Recognition

/// Told every outcome the engine reaches, asks what is bound and performs it. Hearing rather than
/// being called keeps `Assembly` free of logic. Checks no permission: `Listening` creates no tap
/// until Accessibility is held.
@MainActor
final class Performer {
    private let bound: (Gesture) -> Action?
    private let post: ([Keystroke]) -> Void
    private let postMediaKey: (Action.MediaKey) -> Void
    private let clickMiddle: () -> Void
    private let open: (URL) -> Void
    private let runShortcut: (String) -> Void

    init(
        bound: @escaping (Gesture) -> Action?,
        post: @escaping ([Keystroke]) -> Void,
        postMediaKey: @escaping (Action.MediaKey) -> Void,
        clickMiddle: @escaping () -> Void,
        open: @escaping (URL) -> Void,
        runShortcut: @escaping (String) -> Void
    ) {
        self.bound = bound
        self.post = post
        self.postMediaKey = postMediaKey
        self.clickMiddle = clickMiddle
        self.open = open
        self.runShortcut = runShortcut
    }

    /// Only a fired gesture acts, never a tap or a refusal; one with nothing bound is discarded.
    func heard(_ outcome: Outcome) {
        guard case let .gesture(gesture, _) = outcome, let action = bound(gesture) else { return }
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
