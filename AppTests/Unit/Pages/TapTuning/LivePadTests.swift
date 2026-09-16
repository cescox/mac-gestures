import Foundation
import Testing
import Recognition
import Trackpads

/// What the live pad draws, given what is on the glass.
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
                    position: Position(x: x, y: 55), phase: .down, size: size
                )
            },
            at: landed
        )
        return recogniser.glass
    }

    private func dots(
        _ glass: [Contact], _ acknowledged: [Reported.Rung] = [], at now: Date = Date()
    ) -> [Pad.Dot] {
        LivePad.dots(
            glass, acknowledged, sizes: sizes, at: now,
            date: { Date(timeIntervalSinceNow: $0.value) })
    }

    // MARK: - The light comes from the expiry

    /// A finger with nothing beside it is lit, because one finger is enough to be a tap; a lone
    /// resting palm lights too.
    @Test func aContactWithNothingBesideItIsLit() {
        let drawn = dots(glass([78]))

        #expect(drawn.count == 1)
        #expect(drawn[0].lit)
    }

    @Test func aContactIsLitUntilItsWindowIsAboutToClose() {
        let now = Date()
        let closes = Thresholds().durationCap

        #expect(dots(glass([30, 60]), at: now)[0].lit)
        #expect(!dots(glass([30, 60]), at: now.addingTimeInterval(closes))[0].lit)
    }

    /// A group held past the duration cap keeps its expiry, so a late reading comes out dark.
    @Test func aContactHeldPastItsWindowIsDark() {
        let past = Date().addingTimeInterval(Thresholds().durationCap + 0.05)

        #expect(!dots(glass([30, 60]), at: past)[0].lit)
    }

    @Test func aContactOnAnUnknownTrackpadIsNotDrawn() {
        #expect(dots(glass([30], on: TrackpadNumber(value: 9))).isEmpty)
    }

    // MARK: - Which dot is which

    /// The touch number is the same on both visits; a dot named by it alone would let the
    /// returning finger reclaim its own fading ghost.
    @Test func aFingerThatLandsAgainIsADifferentDot() {
        let (first, second) = doubleTap()

        #expect(dots(first).count == 1)
        #expect(dots(second).count == 1)
        #expect(dots(first)[0].id != dots(second)[0].id)
    }

    /// Named by the tap, a second tap's marks would leave the older set fading as a ghost.
    @Test func aNewerTapTakesOverTheMarksRatherThanLeavingThemBehind() {
        let now = Date()
        let first = Reported.Rung(tap: settled(fingers: 3), at: now)
        let second = Reported.Rung(tap: settled(fingers: 3), at: now.addingTimeInterval(0.3))

        let before = dots([], [first], at: now)
        let after = dots([], [first, second], at: now.addingTimeInterval(0.3))

        #expect(before.count == 3)
        #expect(before.map(\.id) == after.map(\.id))
    }

    /// A second visit by the same touch, late enough that the engine mints a fresh contact.
    private func doubleTap() -> (first: [Contact], second: [Contact]) {
        var recogniser = Recogniser(thresholds: Thresholds())
        let touch = Touch(value: 1)
        func report(_ x: Double, _ phase: Sample.Phase, at time: Instant) -> [Contact] {
            _ = recogniser.read(
                [Sample(
                    touch: touch, trackpad: trackpad, position: Position(x: x, y: 55),
                    phase: phase, size: size
                )],
                at: time)
            return recogniser.glass
        }
        let first = report(30, .down, at: 0)
        _ = report(30, .lifted, at: 0.07)
        _ = recogniser.read([], at: 0.2)
        return (first, report(33, .down, at: 0.25))
    }

    // MARK: - How long a tap is kept

    /// A ring that outlives its retention vanishes mid-flight. A tap stays lit, then fades, and
    /// that whole span must fit.
    @Test func whatThePadStillDrawsIsStillHeld() {
        #expect(Pad.drawsTapFor <= Reported.retention)
    }

    // MARK: - The ring

    /// Every member is rung, including the first to lift: positions come from the tap itself, not
    /// from anything the pad remembered.
    @Test func aTapRingsAtEveryPositionItCarries() {
        let rung = Reported.Rung(tap: settled(fingers: 3), at: Date())

        let rings = LivePad.rings([rung], sizes: sizes)

        #expect(rings.count == 3)
        // The newest tap marks its own dots, which arrive acknowledging it rather than landing.
        let drawn = dots([], [rung])
        #expect(drawn.count == 3)
        #expect(drawn.allSatisfy { $0.acknowledging != nil && $0.lit })
    }

    @Test func aTapOnAnUnknownTrackpadIsNotDrawn() {
        let rung = Reported.Rung(tap: settled(fingers: 2, on: 9), at: Date())

        #expect(LivePad.rings([rung], sizes: sizes).isEmpty)
        #expect(dots([], [rung]).isEmpty)
    }

    /// Only the newest tap marks dots: two nearly coincident sets read far worse than one.
    @Test func onlyTheNewestTapMarksDots() {
        let now = Date()
        let older = Reported.Rung(tap: settled(fingers: 2), at: now.addingTimeInterval(-0.3))
        let newest = Reported.Rung(tap: settled(fingers: 3), at: now)

        #expect(LivePad.rings([older, newest], sizes: sizes).count == 5)
        #expect(dots([], [older, newest], at: now).count == 3)
    }

    /// Named by trackpad as well as tap: two taps can share a clock tick, and equal ids are one
    /// ring.
    @Test func ringsFromTwoTrackpadsInOneInstantStayApart() {
        let at = Date()
        let second = TrackpadNumber(value: 2)
        let both: [TrackpadNumber: Size] = [trackpad: size, second: size]
        let rungs = [
            Reported.Rung(tap: settled(fingers: 2), at: at),
            Reported.Rung(tap: settled(fingers: 2, on: 2), at: at),
        ]

        let ids = LivePad.rings(rungs, sizes: both).map(\.id)

        #expect(ids.count == 4)
        #expect(Set(ids).count == 4)
    }

    /// Built through the engine: nothing outside `Recognition` makes a `Tap`.
    private func settled(fingers: Int, on trackpad: Int = 1) -> Tap {
        var recogniser = Recogniser(thresholds: Thresholds())
        let touching: (Sample.Phase) -> [Sample] = { phase in
            (1 ... fingers).map {
                Sample(
                    touch: Touch(value: $0), trackpad: TrackpadNumber(value: trackpad),
                    position: Position(x: Double($0) * 30, y: 55), phase: phase, size: size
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
