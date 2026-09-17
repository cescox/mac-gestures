import Foundation
import Testing
import enum Recognition.Gesture
import struct Recognition.Thresholds

/// The Demo pad's script, read off the beats it performs: not how it looks, but whether it teaches
/// a gesture that works. The rhythm answers to a threshold the recogniser owns, and only a test in
/// the app target sees both.
@MainActor
@Suite struct DemoPadTests {
    /// A Demo pad cannot teach a gesture the engine refuses, and nothing on screen would say so.
    /// The gap is read from the beat a tap opens, so it is the rhythm a person sees that is
    /// checked.
    @Test(arguments: 2...OfferedGestures.tapCounts.upperBound) func everyPerformedRhythmIsOneTheEngineAccepts(taps: Int) {
        let demo = Demo(
            gesture: Gesture.taps(fingers: 3, count: taps), multiTapInterval: Thresholds().multiTapInterval)

        let struck = demo.performance.filter { $0.does == .tap }

        // Asserted, so a script that stopped tapping could not pass this by having no gaps left.
        #expect(struck.count == taps)
        // Every tap but the last opens the wait for the next one; the last opens the stillness the
        // performance ends on.
        for beat in struck.dropLast() {
            #expect(beat.then < Thresholds().multiTapInterval)
        }
    }

    /// The rhythm reads the interval it is given, not the shipped default: `DemoPad` cannot reach a
    /// monitor, so a caller hands it the user's own value.
    @Test func theRhythmScalesWithTheGivenInterval() {
        let doubled = Demo(
            gesture: Gesture.taps(fingers: 3, count: 2), multiTapInterval: Thresholds().multiTapInterval * 2)

        let first = doubled.performance.first { $0.does == .tap }

        #expect(first?.then ?? 0 > Thresholds().multiTapInterval)
    }

    /// What lets a change of row keep a hand that is already up: `DemoPad` drops the opening beat,
    /// which is only the settling if the landing is what was dropped.
    @Test func theHandLandsFirstAndLeavesAfterEveryTap() {
        let demo = Demo(
            gesture: Gesture.taps(fingers: 5, count: OfferedGestures.tapCounts.upperBound),
            multiTapInterval: Thresholds().multiTapInterval)

        let moves = demo.performance.map(\.does)

        #expect(moves.first == .land)
        #expect(moves.filter { $0 == .land }.count == 1)
        #expect(moves.lastIndex(of: .leave) ?? -1 > moves.lastIndex(of: .tap) ?? 0)
    }

    /// The stillness after the tap outlasts the one before it: the run-up lets the eye arrive, and
    /// the pause is where what just happened registers.
    @Test func theStillnessAfterTheTapOutlastsTheOneBeforeIt() {
        let demo = Demo(
            gesture: Gesture.taps(fingers: 3, count: 1), multiTapInterval: Thresholds().multiTapInterval)

        let settling = demo.performance.first { $0.does == .hold }
        let holding = demo.performance.last { $0.does == .tap }

        #expect((holding?.then ?? 0) >= (settling?.then ?? 0) * 3)
    }
}
