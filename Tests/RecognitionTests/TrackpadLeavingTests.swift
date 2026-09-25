import Testing

import Recognition

/// macOS ends the touches resting on the trackpads that stay, and never says which one left;
/// neither the ending nor what the silent one held is judged.
@Suite struct TrackpadLeavingTests {
    /// macOS reports the resting fingers once more, then ends them: a rest that long was never a
    /// tap.
    @Test func aHandRestingWhenAnotherTrackpadLeavesIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.trackpadLeft(at: 5)
        let reported = recogniser.read(stream.report(), at: 5.004)
        stream.lifts(1, 2, 3)
        let ended = recogniser.read(stream.report(), at: 5.014)
        let later = recogniser.read([], at: 6)

        #expect((reported + ended + later).taps.isEmpty)
    }

    /// macOS does not say which trackpad left: the one silent for a dropout interval is it, and
    /// what it held goes unjudged.
    @Test func whatTheTrackpadThatLeftWasHoldingIsForgottenUnjudged() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(3, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 0.95)
        recogniser.trackpadLeft(at: 1)
        _ = recogniser.read(stream.report(), at: 1.005)

        let sweep = Instant(1) + Recogniser.dropoutInterval
        #expect(recogniser.nextRead == sweep)
        let settled = recogniser.read([], at: sweep)

        #expect(settled.taps.isEmpty)
        #expect(recogniser.glass.contacts.map(\.trackpad.value) == [1, 1])
    }
}
