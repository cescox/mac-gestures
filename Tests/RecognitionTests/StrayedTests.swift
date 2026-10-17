import Testing

import Recognition

/// What is not a tap: a stroke held past its tap window, and one whose fingers strayed apart past
/// the drift, the one refusal published (as `strayed`) and only while the window was still open.
@Suite struct StrayedTests {
    /// Here one finger goes each way, so the stroke as a whole went nowhere.
    @Test func aStrokeWhoseFingersMovedPastTheDriftApartStrayed() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.07
        )
        #expect(settled.tapped.isEmpty)
        #expect(settled.fired.isEmpty)
        #expect(settled.strayed.map(\.travel) == [Millimetres(4)])
    }

    /// It is a tap that failed, not a gesture of its own, so the taps either side are one count.
    @Test func aStrayInsideACountLeavesItStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var concluded: [GestureEvent] = []

        concluded += recogniser.read([down(1), down(2)], at: 0)
        concluded += recogniser.read([up(1), up(2)], at: 0.060)
        concluded += recogniser.read(
            [down(3, at: Position(x: 40, y: 50)), down(4, at: Position(x: 60, y: 50))], at: 0.150)
        concluded += recogniser.read(
            [up(3, at: Position(x: 36, y: 50)), up(4, at: Position(x: 64, y: 50))], at: 0.210)
        concluded += recogniser.read([down(5), down(6)], at: 0.300)
        concluded += recogniser.read([up(5), up(6)], at: 0.360)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.strayed.count == 1)
        #expect(concluded.fired == [Gesture.tap(fingers: 2, count: 2)])
    }

    /// Unlike a stroke that strayed, nothing at all is published.
    @Test func aStrokeHeldPastTheTapWindowIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        let lifted = recogniser.read([up(1), up(2)], at: 0.3)

        #expect(lifted.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// The window is the stroke's, never a finger's own: staggered fingers can outlive it though
    /// each was down for less than a tap. Nothing is published and a count under way does not wait
    /// for it.
    ///
    /// A third finger lingers past the window; with the trackpad clear the stroke is judged in the
    /// read that lifts it, leaving nothing to hold back.
    @Test func aStaggeredStrokeThatOutlivesItsWindowNeitherPublishesNorHoldsTheCountBack() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2)
        _ = recogniser.read(stream.report(), at: 0.050)
        let fires = Instant(0.050) + Thresholds.shippedMultiTapInterval

        stream.lands(3)
        _ = recogniser.read(stream.report(), at: 0.100)
        stream.lands(4, 5)
        _ = recogniser.read(stream.report(), at: 0.170)
        stream.lifts(3)
        _ = recogniser.read(stream.report(), at: 0.330)
        stream.lifts(4)
        let counted = recogniser.read(stream.report(), at: fires)
        stream.lifts(5)
        let settled = recogniser.read(stream.report(), at: 0.500) + recogniser.everythingStillOwed()

        #expect(counted.fired == [Gesture.tap(fingers: 2, count: 1)])
        #expect(settled.isEmpty)
    }

    /// The window closed under the fingers, so answering that they strayed would be a second reason
    /// for the same refusal. Apart, because fingers going past the drift together are a swipe.
    @Test func aStrokeThatOutlivedTheWindowAndMovedApartIsSilentRatherThanStrayed() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.3
        )

        #expect(settled.isEmpty)
        #expect(recogniser.advance(to: 0.5).isEmpty)
    }
}
