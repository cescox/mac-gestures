import Testing

import Recognition

/// A trackpad disconnected: macOS ends the touches resting on the trackpads that stay, and never
/// says which one left.
@Suite struct DisconnectedTrackpadTests {
    /// The resting fingers are reported once more, then ended, as the stream reports them.
    @Test func aHandRestingWhenAnotherTrackpadIsDisconnectedIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        for second in 0 ..< 5 {
            _ = recogniser.read(stream.report(), at: Instant(Double(second)))
        }
        _ = recogniser.read(.disconnected, at: 5)
        let reported = recogniser.read(stream.report(), at: 5.004)
        stream.lifts(1, 2, 3)
        let ended = recogniser.read(stream.report(), at: 5.014)
        let later = recogniser.advance(to: 6)

        #expect((reported + ended + later).tapped.isEmpty)
    }

    /// Every trackpad still here reports straight away, so one silent for a dropout interval has
    /// left.
    @Test func whatTheTrackpadThatLeftWasHoldingIsForgottenUnjudged() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(3, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 0.95)
        _ = recogniser.read(.disconnected, at: 1)
        _ = recogniser.read(stream.report(), at: 1.005)

        let sweep = Instant(1) + Recogniser.dropoutInterval
        #expect(recogniser.deadline == sweep)
        let settled = recogniser.advance(to: sweep)

        #expect(settled.tapped.isEmpty)
        #expect(recogniser.strokes.contacts.map(\.trackpad.value) == [1, 1])
    }

    /// The sweep takes only what the silent trackpad held: here a finger taps beside two resting
    /// ones, settling at the sweep's own instant.
    @Test func theSweepLeavesWhatTheTrackpadsThatStayHoldAsItWas() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(3, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 0)
        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(4)
        _ = recogniser.read(stream.report(), at: 0.95)
        _ = recogniser.read(.disconnected, at: 1)
        stream.lifts(4)
        _ = recogniser.read(stream.report(), at: 1)

        let settled = recogniser.advance(to: Instant(1) + Recogniser.dropoutInterval)

        #expect(settled.tapped.map(\.fingers) == [1])
    }

    /// The sweep forgets everything the silent trackpad kept, so a touch reported afterwards at the
    /// spot a resting finger ended, under the same identity, is a finger landing.
    @Test func aRestingFingerLetGoOnTheTrackpadThatLeftIsNotGivenBackAfterTheSweep() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(3, at: thumb, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 0)
        let resting = try #require(recogniser.strokes.contacts.first { $0.position == thumb }?.id)
        stream.lifts(3, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 1)
        _ = recogniser.advance(to: Instant(1) + Recogniser.dropoutInterval)
        _ = recogniser.read(.disconnected, at: 1.2)
        _ = recogniser.read(stream.report(), at: 1.205)
        _ = recogniser.advance(to: Instant(1.2) + Recogniser.dropoutInterval)
        stream.lands(3, at: thumb, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 1.5)

        #expect(recogniser.strokes.contacts.with(resting) == nil)
        #expect(recogniser.strokes.contacts.first { $0.position == thumb }?.landed == 1.5)
    }
}
