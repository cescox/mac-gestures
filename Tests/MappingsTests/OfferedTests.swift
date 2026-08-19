import Mappings
import Testing

/// The offer as a rule, not its current numbers; `ScoreTests` guards the numbers against
/// recordings.
@Suite struct OfferedTests {
    /// Offering one or two fingers would bind an action to the pointer.
    @Test func neitherPointingNorScrollingIsOffered() {
        #expect(!Offered.fingers.contains(1))
        #expect(!Offered.fingers.contains(2))
    }
}
