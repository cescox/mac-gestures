import Testing

import Recognition

/// The engine's calls, and the time they are made at: never earlier than a read it has already
/// taken.
@Suite struct RecogniserTests {
    /// A machine that sleeps in the timer's window fires it late with an instant already behind
    /// handled reports. Without clamping, a lift is stamped before its own landing and a tap comes
    /// out with a negative duration.
    @Test func timeNeverRunsBackwards() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 1.0)

        #expect(recogniser.read([up(1), up(2)], at: 0.5).taps.map(\.lifted) == [1.0])
    }
}
