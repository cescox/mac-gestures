import Foundation
import Mappings
import Testing
import struct Recogniser.Gesture
import struct Recogniser.Thresholds

/// The Demo pad's script, read off what it draws: not how it looks, but whether it teaches a
/// gesture that works. The rhythm answers to a threshold the recogniser owns, and only a test in
/// the app target sees both.
@MainActor
@Suite struct DemoPadTests {
    /// Every rhythm the product performs is one the recogniser would accept. The gap between two
    /// taps is read from what the pad is told to draw, not from the constant behind it: nothing on
    /// screen would show a rhythm the engine refuses.
    @Test(arguments: 2...Offered.tapCeiling) func everyPerformedRhythmIsOneTheEngineAccepts(taps: Int) {
        let demo = Demo(gesture: Gesture(fingers: 3, taps: taps))

        // Found, not written down: the first instant every tap has fired. A hand-picked sample
        // would copy the tempo and go stale.
        guard let sample = stride(from: 0, through: 8, by: 0.01)
            .first(where: { demo.moment(at: $0).taps.count == taps }) else {
            Issue.record("no instant in the first 8 s of the loop has all \(taps) taps drawn")
            return
        }
        let drawn = demo.moment(at: sample).taps

        // Ages run oldest first, so consecutive differences are the gaps between tap onsets.
        let gaps = zip(drawn, drawn.dropFirst()).map { $0.age - $1.age }
        for gap in gaps {
            #expect(gap < Thresholds().multiTapInterval)
        }
    }

    /// A hand already up stays up when the row changes; one that is not there has to land first, or
    /// the pad posts a dot at full brightness having never arrived.
    @Test func theHandIsUpForTheWholeOfItsPerformance() {
        let demo = Demo(gesture: Gesture(fingers: 5, taps: Offered.tapCeiling))
        #expect(demo.handIsUp(at: 1.5))
        // The top of a loop is the arrival itself: nothing is up yet to be kept.
        #expect(!demo.handIsUp(at: 0))
    }
}
