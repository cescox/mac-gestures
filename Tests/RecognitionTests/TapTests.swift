import Testing

import Recognition

/// What is not a tap: a stroke held past its tap window, or one whose fingers strayed apart past
/// the drift, the one refusal published, and only while the window was open.
@Suite struct TapTests {
    @Test func aStrokeWhoseFingersStrayedPastTheDriftApartIsRefusedForTravel() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.07
        )
        #expect(settled.taps.isEmpty)
        #expect(settled.fired.isEmpty)
        #expect(settled.refused.map(\.travel) == [Millimetres(4)])
    }

    @Test func aStrokeHeldPastTheTapWindowIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        let lifted = recogniser.read([up(1), up(2)], at: 0.3)

        #expect(lifted.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// The window is the stroke's, never a finger's: staggered fingers are one stroke that can
    /// outlive it while each finger was down for less than a tap. A third finger lingers so the pad
    /// is not clear.
    @Test func aStaggeredStrokeThatOutlivesItsWindowNeitherPublishesNorHoldsTheCountBack() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2)
        _ = recogniser.read(stream.report(), at: 0.050)
        let fires = Instant(0.050) + Thresholds().multiTapInterval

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

        #expect(counted.fired == [Gesture.taps(fingers: 2, count: 1)])
        #expect(settled.isEmpty)
    }

    /// A stroke that outlived the window and strayed apart says nothing: the window closing already
    /// showed no tap was coming, so a travel refusal would be a second reason.
    @Test func aStrokeThatOutlivedTheWindowAndStrayedApartIsSilentRatherThanRefused() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.3
        )

        #expect(settled.isEmpty)
        #expect(recogniser.read([], at: 0.5).isEmpty)
    }
}
