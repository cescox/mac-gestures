import Foundation
import Testing
import Recognition
import Trackpads

/// What the live pad draws, given what is on the glass. The producer holds only what a redraw
/// cannot recover: the light coming from `expires` alone, and a departed dot freezing where the eye
/// last saw it.
@Suite @MainActor struct LivePadTests {
    private let trackpad = TrackpadNumber(value: 1)
    private let size = Size(millimetresWide: 156, high: 110)

    private var sizes: [TrackpadNumber: Size] { [trackpad: size] }

    /// What the engine publishes with those fingers down, built through the engine: `expires` is
    /// the engine's to decide, and one set by a test would be a shape the engine never produces.
    private func glass(_ xs: [Double], landed: Instant = 0, on trackpad: TrackpadNumber? = nil) -> [Contact] {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(
            xs.enumerated().map { index, x in
                Sample(
                    touch: Touch(value: index + 1), trackpad: trackpad ?? self.trackpad,
                    position: Position(x: x, y: 55), phase: .down
                )
            },
            at: landed
        )
        return recogniser.glass
    }

    private func moment(
        _ producer: Producer, _ glass: [Contact], at now: Date, rung: [Reported.Rung] = []
    ) -> Pad.Moment {
        producer.moment(
            at: now, glass: glass, sizes: sizes, rung: rung,
            date: { Date(timeIntervalSinceNow: $0.value) }
        )
    }

    // MARK: - The light comes from the expiry

    /// A finger with nothing beside it is lit, because one finger is enough to be a tap; a lone
    /// resting palm lights too.
    @Test func aContactWithNothingBesideItIsLit() {
        let producer = Producer()

        let drawn = moment(producer, glass([78]), at: Date())

        #expect(drawn.dots.count == 1)
        guard case let .member(closesIn) = drawn.dots[0].membership else {
            Issue.record("a lone contact was not lit")
            return
        }
        #expect(closesIn > 0.2 && closesIn < 0.3)
    }

    /// A contact whose group still has time is lit, and the pad is told how long it has, so the
    /// light dies through the close rather than blinking out at it.
    @Test func aContactWithAnExpiryIsLitUntilItCloses() {
        let producer = Producer()

        let drawn = moment(producer, glass([30, 60]), at: Date())

        guard case let .member(closesIn) = drawn.dots[0].membership else {
            Issue.record("a dot with an expiry was not lit")
            return
        }
        #expect(closesIn > 0.2 && closesIn < 0.3)
    }

    // MARK: - What a departure freezes

    /// The pad holds nothing back: a contact the trackpad merely dropped is on the glass until the
    /// engine concludes otherwise, so anything missing has gone and its fade begins on the next
    /// frame.
    @Test func aDotOffTheGlassDepartsAtOnce() {
        let producer = Producer()
        let now = Date()

        _ = moment(producer, glass([30, 60]), at: now)
        let after = moment(producer, [], at: now.addingTimeInterval(0.01))

        #expect(after.dots.count == 2)
        #expect(after.dots.allSatisfy { if case .lifted = $0.presence { true } else { false } })
    }

    /// The stream reports faster than the pad redraws, so the engine's newer position is a spot the
    /// screen never showed: freezing from it is a jump.
    @Test func aDepartedDotFreezesWhereItWasLastDrawn() {
        let producer = Producer()
        let now = Date()

        _ = moment(producer, glass([30, 60]), at: now)
        // The finger moves, but the pad never redraws before it lifts.
        let after = moment(producer, [], at: now.addingTimeInterval(0.01))

        #expect(after.dots.count == 2)
        #expect(after.dots.contains { abs($0.position.x - 30 / 156) < 1e-9 })
        if case .lifted = after.dots[0].presence {} else { Issue.record("a departed dot was not lifting") }
    }

    @Test func aDotThatWasLitEndsAtTheLift() {
        let producer = Producer()
        let now = Date()

        _ = moment(producer, glass([30, 60]), at: now)
        let after = moment(producer, [], at: now.addingTimeInterval(0.01))

        if case .ended = after.dots[0].membership {} else { Issue.record("a lit dot did not end at its lift") }
    }

    /// A group held past the duration cap keeps its expiry, so a departure must report the true,
    /// possibly negative figure: anything else would flare the dot at the moment it should be
    /// dimmest.
    @Test func aDotHeldPastItsExpiryLeavesWithItsWindowAlreadyClosed() {
        let producer = Producer()
        let now = Date()
        let past = Thresholds().durationCap + 0.05

        _ = moment(producer, glass([30, 60]), at: now)
        // Still down, but its window has closed: the light has reached grey.
        _ = moment(producer, glass([30, 60]), at: now.addingTimeInterval(past))
        let after = moment(producer, [], at: now.addingTimeInterval(past + 0.01))

        guard case let .ended(closingFrom, _) = after.dots[0].membership else {
            Issue.record("a dot that had left was not ending")
            return
        }
        #expect(closingFrom < 0)
    }

    // MARK: - How long a departure is kept

    /// Whatever the pad still draws is still held: break the order and a ring vanishes part-way
    /// through its flight. A tap is drawn for longer than a dot, so `fadeOut` alone understates the
    /// span.
    @Test func whatThePadStillDrawsIsStillHeld() {
        #expect(Pad.drawsTapFor <= Reported.retention)
    }

    // MARK: - The ring

    /// Every member is rung, including the first to lift: positions come from the tap itself, not
    /// from anything the pad remembered.
    @Test func aTapRingsAtEveryPositionItCarries() {
        let producer = Producer()
        let now = Date()
        let rung = Reported.Rung(tap: settled(fingers: 3), at: now)

        let drawn = moment(producer, [], at: now, rung: [rung])

        #expect(drawn.taps.count == 1)
        #expect(drawn.taps[0].positions.count == 3)
        #expect(drawn.dots.count == 3)
    }

    @Test func aTapOnAnUnknownTrackpadIsNotDrawn() {
        let producer = Producer()
        let now = Date()
        let rung = Reported.Rung(tap: settled(fingers: 2, on: 9), at: now)

        #expect(moment(producer, [], at: now, rung: [rung]).taps.isEmpty)
    }

    // MARK: - The rectangle drawn behind the dots

    @Test func neverAdoptsATouchedTrackpadsOwnShape() {
        let producer = Producer()
        let builtIn = TrackpadNumber(value: 2)

        let drawn = producer.moment(
            at: Date(), glass: glass([78], on: builtIn),
            sizes: [builtIn: Size(millimetresWide: 157, high: 97)],
            rung: [], date: { Date(timeIntervalSinceNow: $0.value) }
        )

        #expect(drawn.proportions == nil)
    }

    /// Built through the engine: nothing outside `Recognition` makes a `Tap`.
    private func settled(fingers: Int, on trackpad: Int = 1) -> Tap {
        var recogniser = Recogniser(thresholds: Thresholds())
        let touching: (Sample.Phase) -> [Sample] = { phase in
            (1 ... fingers).map {
                Sample(
                    touch: Touch(value: $0), trackpad: TrackpadNumber(value: trackpad),
                    position: Position(x: Double($0) * 30, y: 55), phase: phase
                )
            }
        }
        _ = recogniser.read(touching(.down), at: 0)
        // A clear pad settles its group at the lift; one with a finger down waits the interval out.
        let settled = recogniser.read(touching(.lifted), at: 0.070)
            + recogniser.read([], at: 0.2)
        for outcome in settled {
            if case let .tap(tap, _) = outcome { return tap }
        }
        preconditionFailure("the engine settled no tap from a clean one")
    }
}
