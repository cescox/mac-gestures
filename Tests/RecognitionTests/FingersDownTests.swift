import Testing

import Recognition

/// Fingers down: how many fingers a press made now would be made by, counting those that came as
/// part of the hand and not one resting before it arrived.
@Suite struct FingersDownTests {
    /// The trackpad hides a resting thumb while fingers land and may report it again in the same
    /// report, so a press sees four touches and three fingers.
    @Test func aThumbReportedAgainBesideTheFingersIsNotCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let fingers = [Position(x: 60, y: 60), Position(x: 80, y: 60), Position(x: 100, y: 60)]
        func landing(_ touches: [Int]) -> [Touch] {
            zip(touches, fingers).map { down($0, at: $1) }
        }

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read(landing([2, 3, 4]) + [up(1, at: thumb)], at: 1.000)
        _ = recogniser.read([up(2, at: fingers[0]), up(3, at: fingers[1]), up(4, at: fingers[2])]
            + [down(1, at: thumb)], at: 1.100)
        _ = recogniser.read(landing([5, 6, 7]) + [up(1, at: thumb)], at: 1.600)
        _ = recogniser.read(landing([5, 6, 7]) + [down(1, at: thumb)], at: 1.640)

        #expect(recogniser.fingersDown == 3)
    }

    @Test func fingersThatLandedTogetherAreCountedWhateverTheirNumber() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(recogniser.fingersDown == 4)
    }

    /// A person settling a hand before pressing places it a finger at a time.
    @Test func fingersPlacedOneByOneAreCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 60, y: 60))
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2, at: Position(x: 80, y: 60))
        _ = recogniser.read(stream.report(), at: 0.150)
        stream.lands(3, at: Position(x: 100, y: 60))
        _ = recogniser.read(stream.report(), at: 0.300)

        #expect(recogniser.fingersDown == 3)
    }

    /// One that had outlived its tap window when the next finger landed was lying there, not
    /// placed.
    @Test func aFingerRestingBeforeTheHandArrivedIsNotCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(9, at: thumb)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(1, at: Position(x: 60, y: 60))
        _ = recogniser.read(stream.report(), at: 0.500)
        stream.lands(2, at: Position(x: 80, y: 60))
        _ = recogniser.read(stream.report(), at: 0.650)

        #expect(recogniser.fingersDown == 2)
    }

    /// The event filter answers as the button goes down, and a finger that just lifted is not
    /// pressing.
    @Test func aFingerThatHasJustLiftedIsNotCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(4)
        _ = recogniser.read(stream.report(), at: 0.500)

        #expect(recogniser.fingersDown == 3)
    }

    @Test func nothingOnTheGlassIsNoFingersDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        #expect(recogniser.fingersDown == 0)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.070)

        #expect(recogniser.fingersDown == 0)
    }
}
