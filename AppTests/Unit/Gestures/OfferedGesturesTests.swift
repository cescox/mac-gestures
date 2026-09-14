import Testing

/// The offered gestures, as the rule they follow. `ScoreTests` holds no run past three taps, so a
/// tap count beyond that is offered unscored.
@Suite struct OfferedGesturesTests {
    /// Offering one or two fingers would bind an action to the pointer.
    @Test func neitherPointingNorScrollingIsOffered() {
        #expect(!OfferedGestures.fingerCounts.contains(1))
        #expect(!OfferedGestures.fingerCounts.contains(2))
    }
}
