import Foundation
import Recognition
import Testing

/// The closures stand in for the rest of the Mac, so every test is about what `Performer` decides.
@MainActor
@Suite struct PerformerTests {
    /// A refusal is not a gesture, and neither is a tap: firing on one would fire twice per double
    /// tap.
    @Test func anOutcomeThatIsNotAGestureFiresNothing() {
        let watched = Watched(bound: { _ in .middleClick })

        watched.performer.heard(.tap(Settled.tap(fingers: 3), at: 0))
        watched.performer.heard(.refused(Settled.refusal(travelling: 9), at: 0))

        #expect(watched.isSilent)
    }

    /// Ordinary pointing reaches a one-finger tap constantly.
    @Test func aGestureWithNothingBoundDoesNothing() {
        let watched = Watched(bound: { _ in nil })

        watched.performer.heard(.fired(Gesture.taps(fingers: 1, count: 1), at: 0))

        #expect(watched.isSilent)
    }

    @Test func theActionBoundToTheGestureThatFiredIsTheOneRun() {
        let watched = Watched(bound: { $0 == Gesture.taps(fingers: 4, count: 2) ? .middleClick : nil })

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 2), at: 0))
        #expect(watched.middleClicks == 0)

        watched.performer.heard(.fired(Gesture.taps(fingers: 4, count: 2), at: 0))
        #expect(watched.middleClicks == 1)
    }

    /// A key combination leaves as one call: posting it a key at a time would let two gestures
    /// interleave modifiers.
    @Test func aKeyCombinationIsPostedAsItsWholeSequence() {
        let watched = Watched(bound: { _ in nil })
        let copy = KeyCombination(key: 8, modifiers: .command)

        watched.performer.perform(.keyCombination(copy))

        #expect(watched.posted == [copy.keystrokes])
    }

    @Test func aLoneModifierIsPostedAsKeystrokes() {
        let watched = Watched(bound: { _ in nil })

        watched.performer.perform(.modifier(.rightOption))

        #expect(watched.posted == [Action.ModifierKey.rightOption.keystrokes])
        #expect(watched.posted.first?.map(\.key) == [61, 61])
    }

    /// A media key is not a keystroke: macOS carries it as a system-defined event with no keycode.
    @Test func everyOtherKindLeavesByItsOwnRoute() {
        let watched = Watched(bound: { _ in nil })
        let app = URL(fileURLWithPath: "/Applications/Calculator.app")
        let site = URL(string: "https://example.com")!

        watched.performer.perform(.mediaKey(.mute))
        watched.performer.perform(.middleClick)
        watched.performer.perform(.runShortcut(name: "Start Recording"))
        watched.performer.perform(.openApp(app))
        watched.performer.perform(.openURL(site))

        #expect(watched.posted.isEmpty)
        #expect(watched.mediaKeys == [.mute])
        #expect(watched.middleClicks == 1)
        #expect(watched.shortcuts == ["Start Recording"])
        #expect(watched.opened == [app, site])
    }

    // MARK: - A gesture macOS has

    @Test func aBoundGestureMacOSHasIsWithheldAndReported() {
        let lookUp = SystemGesture.taking { $0.fingers == 3 }
        let watched = Watched(bound: { _ in .middleClick }, owner: { _ in lookUp })

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 1), at: 0))

        #expect(watched.isSilent)
        #expect(
            watched.withheld == [Withheld(gesture: Gesture.taps(fingers: 3, count: 1), by: "Look up")])
    }

    @Test func aBoundGestureNobodyOwnsIsPerformed() {
        let watched = Watched(bound: { _ in .middleClick }, owner: { _ in nil })

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 1), at: 0))

        #expect(watched.middleClicks == 1)
        #expect(watched.withheld.isEmpty)
    }

    @Test func anOwnedGestureWithNothingBoundReportsNothing() {
        let lookUp = SystemGesture.taking { _ in true }
        let watched = Watched(bound: { _ in nil }, owner: { _ in lookUp })

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 1), at: 0))

        #expect(watched.isSilent)
        #expect(watched.withheld.isEmpty)
    }

    // MARK: -

    private struct Withheld: Equatable {
        let gesture: Gesture
        let by: String
    }

    /// Records what the performer was asked to do. A class: a `Performer`'s closures outlive the
    /// call.
    @MainActor
    private final class Watched {
        var posted: [[Keystroke]] = []
        var mediaKeys: [Action.MediaKey] = []
        var middleClicks = 0
        var opened: [URL] = []
        var shortcuts: [String] = []
        var withheld: [Withheld] = []

        private(set) var performer: Performer!

        init(
            bound: @escaping (Gesture) -> Action?,
            owner: @escaping (Gesture) -> SystemGesture? = { _ in nil }
        ) {
            performer = Performer(
                bound: bound,
                owner: owner,
                post: { [weak self] in self?.posted.append($0) },
                postMediaKey: { [weak self] in self?.mediaKeys.append($0) },
                clickMiddle: { [weak self] in self?.middleClicks += 1 },
                open: { [weak self] in self?.opened.append($0) },
                runShortcut: { [weak self] in self?.shortcuts.append($0) },
                withheld: { [weak self] gesture, owner, _ in
                    self?.withheld.append(Withheld(gesture: gesture, by: owner.name))
                })
        }

        var isSilent: Bool {
            posted.isEmpty && mediaKeys.isEmpty && middleClicks == 0 && opened.isEmpty
                && shortcuts.isEmpty
        }
    }
}
