import Testing

/// The rule the catalogue follows, not the numbers it holds: `ScoreTests` asserts those.
@Suite struct OfferedGesturesTests {
    /// Offering one or two fingers would bind an action to the pointer.
    @Test func neitherPointingNorScrollingIsOffered() {
        #expect(!OfferedGestures.fingerCounts.contains(1))
        #expect(!OfferedGestures.fingerCounts.contains(2))
    }
}
