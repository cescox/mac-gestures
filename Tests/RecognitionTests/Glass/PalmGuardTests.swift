import Testing

import Recognition

/// The guard's shape: where the edge of the guarded area is. `GuardedContactTests` covers what the
/// engine does with a contact inside.
@Suite struct PalmGuardTests {
    private let guarded = PalmGuard(width: 7)

    /// Inclusive, on every one of the three edges.
    @Test func theEdgeOfTheGuardIsInsideIt() {
        #expect(guarded.covers(Position(x: 78, y: 7), on: corpusSize))
        #expect(guarded.covers(Position(x: 7, y: 30), on: corpusSize))
        #expect(guarded.covers(Position(x: 149, y: 30), on: corpusSize))
        #expect(!guarded.covers(Position(x: 78, y: 7.01), on: corpusSize))
        #expect(!guarded.covers(Position(x: 7.01, y: 30), on: corpusSize))
        #expect(!guarded.covers(Position(x: 148.99, y: 30), on: corpusSize))
    }

    @Test func theSidesAreGuardedOnlyUpToHalfTheHeight() {
        #expect(guarded.covers(Position(x: 2, y: 55), on: corpusSize))
        #expect(!guarded.covers(Position(x: 2, y: 55.01), on: corpusSize))
        #expect(!guarded.covers(Position(x: 154, y: 80), on: corpusSize))
        #expect(guarded.covers(Position(x: 2, y: 2), on: corpusSize))
    }

    @Test func theTopEdgeIsNeverGuarded() {
        #expect(!guarded.covers(Position(x: 78, y: 110), on: corpusSize))
        #expect(!guarded.covers(Position(x: 78, y: 105), on: corpusSize))
    }

    /// No dimensions means no edges, not a zero width that would guard everything.
    @Test func aTrackpadWithNoDimensionsGuardsNothing() {
        #expect(!guarded.covers(Position(x: 0, y: 0), on: Size(millimetresWide: 0, high: 0)))
    }

    @Test func theRightEdgeIsTheTrackpadsOwn() {
        let narrow = Size(millimetresWide: 100, high: 80)

        #expect(guarded.covers(Position(x: 95, y: 20), on: narrow))
        #expect(!guarded.covers(Position(x: 95, y: 20), on: corpusSize))
    }
}
