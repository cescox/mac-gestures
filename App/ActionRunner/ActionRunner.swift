import Foundation
import Recognition

/// Runs the action bound to each fired gesture, holds a pressed action through a gesture that
/// lasts, or hands a withheld gesture to the log.
///
/// The posting is a seam a test replaces; `withheld` is a closure because nothing under
/// `ActionRunner/` imports the log. The Accessibility permission is not checked here: `Listening`
/// creates no tap without it, so no event reaches this unless actions can run.
@MainActor
final class ActionRunner {
    private let boundActions: BoundActions
    /// The one door out of the app.
    private let posting: Posting
    /// Told of a bound gesture another has, who has it, and when.
    private let withheld: (Gesture, BoundActions.Owner, Instant) -> Void
    private var drags: Drags

    init(
        boundActions: BoundActions,
        posting: Posting,
        trackingSpeed: @escaping @MainActor () -> Double,
        withheld: @escaping (Gesture, BoundActions.Owner, Instant) -> Void
    ) {
        self.boundActions = boundActions
        self.posting = posting
        self.withheld = withheld
        drags = Drags(posting: posting, trackingSpeed: trackingSpeed)
    }

    /// Runs what the event calls for. A tap is not a gesture yet, and running on it would run twice
    /// for every double tap; `clicked` runs on the `fired` right behind it.
    func heard(_ event: GestureEvent) {
        switch event {
        case .tapped, .strayed, .clicked: return
        case let .fired(gesture, at): fired(gesture, at: at)
        case let .began(gesture, hand, by: slide, at): began(gesture, hand, slide: slide, at: at)
        case let .moved(_, id, by: step, at): drags.move(id, by: step, at: at)
        case let .ended(_, id, _): drags.end(id)
        }
    }

    /// Runs what is bound to a fired gesture. Withheld is said only of a gesture that had something
    /// to run: a line for every tap made while *Look up* is on would bury the one that explains a
    /// silent tap.
    private func fired(_ gesture: Gesture, at instant: Instant) {
        switch boundActions.status(of: gesture) {
        case let .running(action)?: run(action)
        case let .withheld(by: owner)?: withheld(gesture, owner, instant)
        case nil where gesture.kind == .click: clickForMacOS(fingers: gesture.fingers)
        case nil, .hidden?: return
        }
    }

    /// A press the filter took, with nothing to run, is the click macOS would have made. Where
    /// the presses were left to macOS, it made that click itself.
    private func clickForMacOS(fingers: Int) {
        guard boundActions.claims.takesPresses(of: fingers) else { return }
        posting.click()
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

    /// A gesture that lasts holds its bound button down until it ends.
    private func began(_ gesture: Gesture, _ hand: Stroke, slide: Slide, at instant: Instant) {
        switch boundActions.status(of: gesture) {
        case let .running(.press(button))?:
            drags.begin(hand, holding: button, slide: slide, at: instant)
        case let .withheld(by: owner)?: withheld(gesture, owner, instant)
        case .running(.launch)?, .hidden?, nil: return
        }
    }
}
