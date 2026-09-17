import CoreGraphics
import Testing

/// How far a lit row is grown back out over the form's own insets, pinned as a rule.
@MainActor
@Suite struct GestureRowTests {
    // Half the narrowest gap between two rows, and never past the box's own edge: a grouped `Form`
    // does not clip a row lit into its neighbour.
    private let unevenRows = [0.0, 30.0, 54.0].map {
        CGRect(x: 0, y: $0, width: 100, height: 20)
    }
    private let tallBox = CGRect(x: 0, y: -100, width: 100, height: 300)

    /// Gaps of 10 and 4: half the narrowest is 2, half the widest would be 5 and half the mean 3.5.
    @Test func theInsetIsHalfTheNarrowestGap() {
        #expect(GestureRow.inset(rows: unevenRows, in: tallBox) == 2)
    }

    /// A `PreferenceKey` collects what its children report in no promised order; unsorted, the gaps
    /// come out negative.
    @Test func theOrderSlotsArriveInDoesNotMatter() {
        #expect(GestureRow.inset(rows: unevenRows.reversed(), in: tallBox) == 2)
    }

    /// A row with no neighbour grows to the box's edge: the single tap alone while Multiple taps
    /// are off.
    @Test func aRowAloneGrowsToTheEdgeOfItsBox() {
        let row = CGRect(x: 0, y: 10, width: 100, height: 16)
        let box = CGRect(x: 0, y: 0, width: 100, height: 36)

        #expect(GestureRow.inset(rows: [row], in: box) == 10)
    }

    @Test func theNearerEdgeOfTheBoxIsTheLimit() {
        let row = CGRect(x: 0, y: 12, width: 100, height: 16)
        let box = CGRect(x: 0, y: 0, width: 100, height: 34)

        #expect(GestureRow.inset(rows: [row], in: box) == 6)
    }

    @Test func noRowsInsetByNothing() {
        #expect(GestureRow.inset(rows: [], in: tallBox) == 0)
    }
}
