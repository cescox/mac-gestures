import Testing

import Recognition

/// How the glass numbers each touch the stream reports: the same touch is the same contact, and a
/// touch numbered afresh is new.
@Suite struct NumberingTests {
    // MARK: - What a phase collapses to

    @Test func aTouchStillOnTheGlassIsDown() {
        for phase in [Touch.Phase.began, .moved, .stationary] {
            var recogniser = Recogniser(thresholds: Thresholds())

            _ = recogniser.read([reported(1, phase)], at: 0)

            #expect(recogniser.strokes.map(\.lifted) == [nil])
        }
    }

    @Test func aTouchOffTheGlassHasLifted() {
        for phase in [Touch.Phase.ended, .cancelled] {
            var recogniser = Recogniser(thresholds: Thresholds())

            _ = recogniser.read([reported(1, .began)], at: 0)

            #expect(recogniser.read([reported(1, phase)], at: 0.050).tapped.map(\.fingers) == [1])
        }
    }

    /// Once numbers are dropped a resting finger's first word can be its end; opened, it would be a
    /// tap.
    @Test func aTouchFirstReportedLiftedOpensNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())

        #expect(recogniser.read([reported(1, .cancelled)], at: 0).isEmpty)
        #expect(recogniser.strokes.isEmpty)
    }

    /// One first heard moved or stationary was there before anything listened: no tap, and it joins
    /// no finger beside it.
    @Test func aTouchFirstHeardAlreadyDownNeverLanded() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var settled: [GestureEvent] = []

        settled += recogniser.read([reported(1, .stationary)], at: 0)
        #expect(recogniser.strokes.map(\.lifted) == [nil])
        settled += recogniser.read(
            [reported(1, .stationary), reported(2, .began, at: Point(x: 0.2, y: 0.2))], at: 0.020)
        settled += recogniser.read(
            [reported(1, .ended), reported(2, .ended, at: Point(x: 0.2, y: 0.2))], at: 0.080)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [1])
    }

    // MARK: - Where a touch is

    /// Normalised positions are not a metric space, so the engine converts once, while the size is
    /// at hand.
    @Test func aContactIsPlacedInMillimetres() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([reported(1, .began, at: Point(x: 0.5, y: 0.5))], at: 0)

        #expect(recogniser.strokes.contacts.map(\.position) == [middleOfTheGlass])
    }

    @Test func aContactCarriesTheSizeOfTheTrackpadItWasReportedOn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let other = Size(millimetresWide: 100, high: 60)

        _ = recogniser.read([down(1, size: other)], at: 0)

        #expect(recogniser.strokes.contacts.map(\.size) == [other])
    }

    // MARK: - Which touch it is

    @Test func aRestingFingerComesBackAsItselfAfterTheStreamFallsSilent() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = recogniser.strokes.contacts.map(\.id)
        _ = recogniser.read([down(1, at: thumb)], at: 1)
        _ = recogniser.read([down(1, at: thumb)], at: 3.5)

        #expect(recogniser.strokes.contacts.map(\.id) == resting)
    }

    @Test func eachTrackpadKeepsOneNumberAcrossItsTouchesAndReports() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 7), down(2, at: thumb, on: 7)], at: 0)
        _ = recogniser.read(
            [down(1, on: 7), down(2, at: thumb, on: 7), down(3, at: palm, on: 7)], at: 1
        )
        _ = recogniser.read([down(4, on: 8)], at: 1)
        let trackpads = recogniser.strokes.contacts.map(\.trackpad)

        #expect(trackpads.count == 4)
        #expect(Set(trackpads.prefix(3)).count == 1)
        #expect(trackpads[3] != trackpads[0])
    }

    @Test func aGapInTheStreamKeepsEveryTrackpad() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 5)], at: 0)
        _ = recogniser.read(.gap, at: 0.010)
        _ = recogniser.read([down(2, on: 5)], at: 0.020)

        #expect(Set(recogniser.strokes.contacts.map(\.trackpad)).count == 1)
    }

    /// So nothing reported later can be read as a contact from before.
    @Test func aTrackpadSeenAgainAfterStoppingIsNumberedAfresh() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 5)], at: 0)
        let before = recogniser.strokes.contacts[0]
        _ = recogniser.read(.stopped, at: 0.5)
        _ = recogniser.read([down(1, on: 5)], at: 1)
        let after = recogniser.strokes.contacts[0]

        #expect(after.trackpad != before.trackpad)
        #expect(after.id != before.id)
    }
}

private func reported(
    _ touch: Int, _ phase: Touch.Phase, at point: Point = Point(x: 0.5, y: 0.5)
) -> Touch {
    Touch(identity: touch, trackpad: 1, point: point, phase: phase, size: corpusSize)
}
