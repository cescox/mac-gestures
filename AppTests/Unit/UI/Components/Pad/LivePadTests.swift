import Foundation
import Testing
import Recognition
import Trackpads

/// What the live pad draws, given what is on the glass: which dots a reading turns into, and how
/// the engine's answers cross into the pad's clock. Transitions are not pinned; a test cannot read
/// them.
@Suite @MainActor struct LivePadTests {
    private let trackpad = TrackpadNumber(value: 1)

    /// One stroke: the fingers landed together, so they share one window, a tap window long.
    private func glass(_ xs: [Double], landed: Instant = 0) -> [Stroke] {
        [Stroke(
            contacts: xs.enumerated().map { index, x in contact(index + 1, at: x, landed: landed) },
            tapWindowCloses: landed + Thresholds().tapWindow
        )]
    }

    private func contact(_ touch: Int, at x: Double, landed: Instant) -> Contact {
        let position = Position(x: x, y: 55)
        return Contact(
            touch: Touch(value: touch), trackpad: trackpad, size: .anyTrackpad, origin: position,
            position: position, landed: landed, lifted: nil, travel: 0
        )
    }

    /// The engine's clock crosses into the reader's exactly where the live pad crosses it.
    private func dots(_ glass: [Stroke], _ acknowledged: [Outcomes.HeardTap] = []) -> [Pad.Dot] {
        LivePad.dots(glass, acknowledged, date: { Date(timeIntervalSinceNow: $0.value) })
    }

    // MARK: - The light comes from the window

    @Test func aContactWithNothingBesideItIsLit() {
        let drawn = dots(glass([78]))

        #expect(drawn.count == 1)
        #expect(drawn[0].light != .out)
    }

    /// The pad is handed the instant the window closes, never a flag read against the clock.
    @Test func aContactIsLitUntilTheInstantItsWindowCloses() {
        let closes = Date(timeIntervalSinceNow: Thresholds().tapWindow)

        guard case let .until(handed) = dots(glass([30, 60]))[0].light else {
            Issue.record("a stroke with a window was not handed its close")
            return
        }
        // Loosely: the test's own crossing reads the clock a moment after the reference did.
        #expect(abs(handed.timeIntervalSince(closes)) < 0.01)
    }

    @Test func aStrokeWithNoWindowIsDark() {
        let guarded = [Stroke(contacts: [contact(1, at: 2, landed: 0)], tapWindowCloses: nil)]

        #expect(dots(guarded)[0].light == .out)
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
        let first = Outcomes.HeardTap(tap: Settled.tap(fingers: 3), at: now)
        let second = Outcomes.HeardTap(tap: Settled.tap(fingers: 3), at: now.addingTimeInterval(0.3))

        let before = dots([], [first])
        let after = dots([], [first, second])

        #expect(before.count == 3)
        #expect(before.map(\.id) == after.map(\.id))
    }

    /// A second visit by the same touch, late enough that the engine reads a fresh contact.
    private func doubleTap() -> (first: [Stroke], second: [Stroke]) {
        (glass([30], landed: 0), glass([33], landed: 0.25))
    }

    // MARK: - How long a tap is kept

    /// A ring that outlives its retention vanishes mid-flight. A tap stays lit, then fades, and
    /// that whole span must fit.
    @Test func whatThePadStillDrawsIsStillHeld() {
        #expect(Pad.acknowledgement + Pad.departure <= Outcomes.retention)
    }

    /// Travel and press are a demonstration's to say; a live finger is drawn where it is.
    @Test func aLiveDotIsHandedWithoutATravelOrAPress() {
        let rung = Outcomes.HeardTap(tap: Settled.tap(fingers: 2), at: Date())

        let drawn = dots(glass([30, 60]), [rung])

        #expect(drawn.count == 4)
        #expect(drawn.allSatisfy { $0.from == nil && !$0.pressed })
    }

    // MARK: - The tap's marks

    /// Marks arrive acknowledging the tap, and lit: handed over grey they would blink dark.
    @Test func aTapMarksEveryPositionItCarries() {
        let rung = Outcomes.HeardTap(tap: Settled.tap(fingers: 3), at: Date())

        let drawn = dots([], [rung])

        #expect(drawn.count == 3)
        #expect(drawn.allSatisfy { $0.acknowledging != nil && $0.light == .on })
    }

    /// Only the newest tap marks dots: two nearly coincident sets read far worse than one.
    @Test func onlyTheNewestTapMarksDots() {
        let now = Date()
        let older = Outcomes.HeardTap(tap: Settled.tap(fingers: 2), at: now.addingTimeInterval(-0.3))
        let newest = Outcomes.HeardTap(tap: Settled.tap(fingers: 3), at: now)

        #expect(dots([], [older, newest]).count == 3)
    }
}
