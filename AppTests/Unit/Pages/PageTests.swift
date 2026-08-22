import Mappings
import Testing

/// The pages, checked against the offer they are built from. `Page.gestures` is `Offered.fingers`
/// mapped, and `Offered` lives in a package target while `Page` lives in `App/`, so the compiler
/// cannot make them agree.
@Suite struct PageTests {
    /// Catches a launch crash: `Page.title` traps on a count it has no entry for, so a raised
    /// `Offered.fingers` would trap as the sidebar draws its first row. It fails by trapping, as
    /// the code under test does.
    @Test func everyOfferedGestureHasATitle() {
        for fingers in Offered.fingers {
            #expect(!Page.gesture(fingers: fingers).title.isEmpty)
        }
    }

    @Test func everyPageIsTitledDistinctly() {
        let titles = (Page.gestures + Page.utilities).map(\.title)
        #expect(Set(titles).count == titles.count)
    }
}
