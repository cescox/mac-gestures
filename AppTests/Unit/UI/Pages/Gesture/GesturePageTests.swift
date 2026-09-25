import CoreGraphics
import Testing

/// How far a lit row is grown back out over the form's own insets, pinned as a rule.
@MainActor
@Suite struct GesturePageTests {
    // Half the narrowest gap between two rows: more would light a row into its neighbour, which a
    // grouped `Form` does not clip.
    private let unevenRows = [0.0, 30.0, 54.0].map {
        CGRect(x: 0, y: $0, width: 100, height: 20)
    }

    /// Gaps of 10 and 4: half the narrowest is 2, half the widest would be 5 and half the mean 3.5.
    @Test func theInsetIsHalfTheNarrowestGap() {
        #expect(GesturePage.inset(rows: unevenRows) == 2)
    }

    /// A `PreferenceKey` collects what its children report in no promised order; unsorted, the gaps
    /// come out negative.
    @Test func theOrderSlotsArriveInDoesNotMatter() {
        #expect(GesturePage.inset(rows: unevenRows.reversed()) == 2)
    }

    @Test func aRowAloneInsetsByNothing() {
        #expect(GesturePage.inset(rows: [CGRect(x: 0, y: 10, width: 100, height: 16)]) == 0)
    }

    @Test func noRowsInsetByNothing() {
        #expect(GesturePage.inset(rows: []) == 0)
    }
}
