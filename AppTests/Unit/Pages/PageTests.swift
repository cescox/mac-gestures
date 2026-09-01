import Testing

/// The pages, checked against the offer they are built from. `Page.gestures` is
/// `OfferedGestures.fingerCounts` mapped and `Page.title` is a switch written by hand, so the
/// compiler cannot make them agree.
@Suite struct PageTests {
    /// Catches a launch crash: `Page.title` traps on a count it has no entry for, so a raised
    /// `OfferedGestures.fingerCounts` would trap as the sidebar draws its first row. It fails by
    /// trapping, as the code under test does.
    @Test func everyOfferedGestureHasATitle() {
        for fingers in OfferedGestures.fingerCounts {
            #expect(!Page.gesture(fingers: fingers).title.isEmpty)
        }
    }

    @Test func everyPageIsTitledDistinctly() {
        let titles = (Page.gestures + Page.utilities).map(\.title)
        #expect(Set(titles).count == titles.count)
    }

    @Test func theOpeningPageIsOneTheSidebarDraws() {
        #expect((Page.gestures + Page.utilities).contains(Page.opening))
    }

    /// `Page.rowID` is what the UI suite finds a row by; a shared one clicks whichever row came
    /// first.
    @Test func everyPageHasADistinctRowID() {
        let ids = (Page.gestures + Page.utilities).map(\.rowID)
        #expect(Set(ids).count == ids.count)
    }
}
