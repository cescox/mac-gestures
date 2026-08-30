import Testing

/// The rule the catalogue follows, not the numbers it holds: `ScoreTests` asserts those.
@Suite struct CatalogueTests {
    /// Offering one or two fingers would bind an action to the pointer.
    @Test func neitherPointingNorScrollingIsOffered() {
        #expect(!Catalogue.fingerCounts.contains(1))
        #expect(!Catalogue.fingerCounts.contains(2))
    }
}
