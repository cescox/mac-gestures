import CoreGraphics
import Testing

/// How far a lit row is grown back out over the form's own insets. Every row today is one height,
/// so any gap would do, but the wrong choice would light a row past its edges into its neighbour,
/// which a grouped `Form` does not clip.
@MainActor
@Suite struct TapActionsTests {
    /// The narrowest gap decides, not the widest or the average.
    @Test func theInsetIsHalfTheNarrowestGap() {
        #expect(TapActions.inset(between: unevenRows) == 2)
    }

    /// A `PreferenceKey` collects what its children report in no promised order; unsorted, the gaps
    /// come out negative.
    @Test func theOrderSlotsArriveInDoesNotMatter() {
        #expect(TapActions.inset(between: unevenRows.reversed()) == 2)
    }

    /// With no gap to measure the answer is 0, not a trap on an empty collection: the pad draws
    /// before the pointer can have reached a row.
    @Test(arguments: [0, 1]) func tooFewRowsToHaveAGapInsetByNothing(rows: Int) {
        #expect(TapActions.inset(between: Array(unevenRows.prefix(rows))) == 0)
    }

    // MARK: -

    private let unevenRows = [0.0, 30.0, 54.0].map {
        CGRect(x: 0, y: $0, width: 100, height: 20)
    }
}
