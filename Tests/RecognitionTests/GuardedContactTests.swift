import Testing

import Recognition

/// A contact that landed inside the palm guard is of no stroke: out of every tap, never a swipe,
/// holding nothing back and displacing nothing, wherever it goes.
@Suite struct GuardedContactTests {
    @Test(arguments: [brush, Position(x: 2, y: 40), Position(x: 154, y: 40)])
    func aBrushLandingInTheGuardWithFourFingersSettlesAFourFingerTap(_ brush: Position) {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3, 4, 9)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
    }

    @Test func aBrushStillDownWhenTheFingersLiftHoldsNothingBack() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3, 4)
        let settled = recogniser.read(stream.report(), at: 0.060)
        stream.lifts(9)
        let later = recogniser.read(stream.report(), at: 0.300) + recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
        #expect(later.tapped.isEmpty)
        #expect(later.strayed.isEmpty)
    }

    /// A healed dropout keeps the landing origin; read as a landing where it came back, a brush
    /// rolling inward would be a finger that landed with the tap.
    @Test func aBrushThatLiftsAndLandsAgainInsideOneTapIsIgnoredEveryTime() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 0.030)
        stream.lands(9, at: Position(x: 120, y: 12))
        _ = recogniser.read(stream.report(), at: 0.050)
        stream.lifts(1, 2, 3, 4, 9)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
    }

    @Test func aContactThatLandsInTheGuardAndSlidesOutStaysOut() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(9, to: Position(x: 120, y: 30))
        _ = recogniser.read(stream.report(), at: 0.030)
        stream.lifts(1, 2, 3, 4, 9)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(settled.strayed.isEmpty)
    }

    /// Read as a lift, a short drag towards the edge would settle as a tap.
    @Test func aContactThatLandsOutsideTheGuardAndSlidesInIsAStrokeLikeAnyOther() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1)
        stream.lands(2, at: Position(x: 120, y: 10))
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1)
        stream.lifts(2, at: brush)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.isEmpty)
        #expect(settled.fired.swipes == [.swipe(fingers: 2, .down)])
        #expect(settled.strayed.isEmpty)
    }

    /// Its origin is what guards it: a return further in must not give it a new one outside the
    /// guard.
    @Test func aRestedBrushThatComesBackFurtherInWithATapStaysOut() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(9, at: brush)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(9)
        settled += recogniser.read(stream.report(), at: 0.300)
        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: Position(x: 120, y: 12))
        settled += recogniser.read(stream.report(), at: 0.350)
        stream.lifts(1, 2, 3, 4, 9)
        settled += recogniser.read(stream.report(), at: 0.400)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(settled.fired == [Gesture.tap(fingers: 4, count: 1)])
    }

    @Test func aRestingFingerThatComesBackInsideTheGuardLeavesTheStrokeItLandedWith() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(2)
        _ = recogniser.read(stream.report(), at: 1.000)
        stream.lands(2, at: brush)
        _ = recogniser.read(stream.report(), at: 1.030)

        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250, nil])
    }

    /// It is never a one-finger tap, so a double tap with a brush after it still fires as a double.
    @Test func aLoneGuardedContactPublishesNothingAndLeavesADoubleTapCounting() {
        var recogniser = Recogniser(thresholds: .guarded)
        var tapping = Tapping()
        var stream = Reporting()
        var settled: [GestureEvent] = []

        settled += tapping.tap(3, landing: 0, lifting: 0.050, through: &recogniser)
        settled += tapping.tap(3, landing: 0.200, lifting: 0.250, through: &recogniser)
        stream.lands(9, at: brush)
        settled += recogniser.read(stream.report(), at: 0.300)
        stream.lifts(9)
        settled += recogniser.read(stream.report(), at: 0.350)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [3, 3])
        #expect(settled.fired == [Gesture.tap(fingers: 3, count: 2)])
    }

    @Test func aContactThatLandedInTheGuardNeverSwipes() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, to: brush + Displacement(dx: 30, dy: 0))
        let slid = recogniser.read(stream.report(), at: 0.050)

        #expect(slid.isEmpty)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.080)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aGuardedContactOnTheGlassIsAStrokeWithNoWindow() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250, nil])
    }

    @Test func withTheGuardOffABrushIsAFingerAndLights() {
        var off = Thresholds()
        off.palmGuard = nil
        var recogniser = Recogniser(thresholds: off)
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0)
        #expect(recogniser.strokes.map(\.fingers) == [5])
        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250])

        stream.lifts(1, 2, 3, 4, 9)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [5])
    }

    @Test func theGuardIsMeasuredFromEachTrackpadsOwnEdges() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting(sizes: [2: Size(millimetresWide: 100, high: 80)])
        let nearTheNarrowPadsRightEdge = Position(x: 97, y: 40)

        stream.lands(1, 2, at: Position(x: 50, y: 40), on: 1)
        stream.lands(3, at: nearTheNarrowPadsRightEdge, on: 1)
        stream.lands(4, 5, at: Position(x: 50, y: 40), on: 2)
        stream.lands(6, at: nearTheNarrowPadsRightEdge, on: 2)
        _ = recogniser.read(stream.report(on: 1), at: 0)
        _ = recogniser.read(stream.report(on: 2), at: 0)
        stream.lifts(1, 2, 3, on: 1)
        stream.lifts(4, 5, 6, on: 2)
        let settled = recogniser.read(stream.report(on: 1), at: 0.060)
            + recogniser.read(stream.report(on: 2), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [3, 2])
    }
}
