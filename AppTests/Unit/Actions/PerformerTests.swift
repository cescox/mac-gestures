import Foundation
import Recognition
import Testing

/// The closures stand in for the rest of the Mac, so every test is about what `Performer` decides.
@MainActor
@Suite struct PerformerTests {
    /// A refusal is not a gesture, and neither is a tap: firing on one would fire twice per double
    /// tap. The tap half cannot be exercised here: only the engine builds a `Tap`.
    @Test func anOutcomeThatIsNotAGestureFiresNothing() {
        let watched = Watched(bound: { _ in .middleClick })

        watched.performer.heard(.travelled(9, at: 0))

        #expect(watched.isSilent)
    }

    /// Ordinary pointing reaches a one-finger tap constantly.
    @Test func aGestureWithNothingBoundDoesNothing() {
        let watched = Watched(bound: { _ in nil })

        watched.performer.heard(.gesture(Gesture(fingers: 1, taps: 1), at: 0))

        #expect(watched.isSilent)
    }

    @Test func theActionBoundToTheGestureThatFiredIsTheOneRun() {
        let watched = Watched(bound: { $0 == Gesture(fingers: 4, taps: 2) ? .middleClick : nil })

        watched.performer.heard(.gesture(Gesture(fingers: 3, taps: 2), at: 0))
        #expect(watched.middleClicks == 0)

        watched.performer.heard(.gesture(Gesture(fingers: 4, taps: 2), at: 0))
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

    // MARK: -

    /// Records what the performer was asked to do. A class: a `Performer`'s closures outlive the
    /// call.
    @MainActor
    private final class Watched {
        var posted: [[Keystroke]] = []
        var mediaKeys: [Action.MediaKey] = []
        var middleClicks = 0
        var opened: [URL] = []
        var shortcuts: [String] = []

        private(set) var performer: Performer!

        init(bound: @escaping (Gesture) -> Action?) {
            performer = Performer(
                bound: bound,
                post: { [weak self] in self?.posted.append($0) },
                postMediaKey: { [weak self] in self?.mediaKeys.append($0) },
                clickMiddle: { [weak self] in self?.middleClicks += 1 },
                open: { [weak self] in self?.opened.append($0) },
                runShortcut: { [weak self] in self?.shortcuts.append($0) })
        }

        var isSilent: Bool {
            posted.isEmpty && mediaKeys.isEmpty && middleClicks == 0 && opened.isEmpty
                && shortcuts.isEmpty
        }
    }
}
