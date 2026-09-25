import Clocks
import Foundation
import Testing
import Recognition

@testable import Trackpads

private let interval = Thresholds().multiTapInterval
private let together = Thresholds().togetherInterval

/// The clock wound by hand: it never fires on its own, so a test chooses when it comes round.
@MainActor
final class HandWoundClock: Scheduling {
    private(set) var setFor: TimeInterval?
    private var pending: (@MainActor () -> Void)?

    func schedule(
        in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void
    ) {
        setFor = seconds
        pending = fire
    }

    func cancel() {
        setFor = nil
        pending = nil
    }

    func fire() {
        let scheduled = pending
        cancel()
        scheduled?()
    }
}

private let size = Size(millimetresWide: 156, high: 110)

private func down(_ touch: Int, at x: Double = 20, on trackpad: Int = 1) -> Sample {
    Sample(
        touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
        position: Position(x: x, y: 20), phase: .down, size: size
    )
}

private func up(_ touch: Int, at x: Double = 20, on trackpad: Int = 1) -> Sample {
    Sample(
        touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
        position: Position(x: x, y: 20), phase: .lifted, size: size
    )
}

@MainActor
private func tap(
    _ fingers: Int, at landing: Instant, on trackpad: Int = 1, through monitor: TrackpadMonitor
) {
    let touches = (0 ..< fingers).map { $0 + Int(landing.value * 1000) * 10 + 1 }
    monitor.read(touches.map { down($0, at: Double($0 % 10) * 20 + 10, on: trackpad) }, at: landing)
    monitor.read(
        touches.map { up($0, at: Double($0 % 10) * 20 + 10, on: trackpad) }, at: landing + 0.070
    )
}

@Suite @MainActor struct TrackpadMonitorTests {
    private func watching(
        clock: HandWoundClock = HandWoundClock(), thresholds: Thresholds = Thresholds()
    ) -> (TrackpadMonitor, HandWoundClock, () -> [Outcome]) {
        // Boxed, so the closure and the reading below see the same array.
        var outcomes: [Outcome] = []
        let monitor = TrackpadMonitor(
            thresholds: thresholds, clock: clock, report: { outcomes.append($0) }
        )
        return (monitor, clock, { outcomes })
    }

    // MARK: - Numbers dropped

    /// A finger down at the stop would otherwise stay on the pad for good.
    @Test func droppingTheTrackpadNumbersEmptiesTheGlass() {
        let (monitor, _, outcomes) = watching()

        monitor.read([down(1, at: 10)], at: 0)
        monitor.stop()

        #expect(monitor.glass.isEmpty)
        #expect(outcomes().isEmpty)
    }

    /// Nothing else would wake the engine when the wait is over.
    @Test func aFingerOnATrackpadThatLeftGoesOnceTheOthersHaveReported() {
        let (monitor, timer, outcomes) = watching()

        monitor.read([down(1, at: 10, on: 2)], at: 0)
        monitor.heard(.trackpadLeft)
        timer.fire()

        #expect(monitor.glass.isEmpty)
        #expect(outcomes().isEmpty)
    }

    // MARK: - What the scroll filter is told

    /// A report is one trackpad's, so the next report replaces the count whichever trackpad sends
    /// it.
    @Test func eachReportTellsTheFilterHowManyTouchesItLeftDown() {
        let (monitor, _, _) = watching()

        monitor.reported([down(1), down(2), up(3)], at: 0)
        let first = monitor.filter.touchesDown
        monitor.reported([down(4, on: 2)], at: 0.010)

        #expect(first == 2)
        #expect(monitor.filter.touchesDown == 1)
    }

    @Test func theTimersReadLeavesTheCountAlone() {
        let (monitor, _, _) = watching()

        monitor.reported([down(1), down(2), down(3)], at: 0)
        monitor.read([], at: 1)

        #expect(monitor.filter.touchesDown == 3)
    }

    @Test func aGapInTheStreamZeroesTheCount() {
        let (monitor, _, _) = watching()

        monitor.reported([down(1), down(2)], at: 0)
        monitor.heard(.tapReenabled)

        #expect(monitor.filter.touchesDown == 0)
    }

    @Test func everyOutcomeReachesTheReport() async {
        let (monitor, timer, outcomes) = watching()

        tap(3, at: 0, through: monitor)
        timer.fire()

        #expect(outcomes().taps.map(\.fingers) == [3])
    }

    @Test func aTapBecomesAGestureWhenTheTimerFires() async {
        let (monitor, timer, outcomes) = watching()

        tap(3, at: 0, through: monitor)
        timer.fire()
        timer.fire()

        #expect(outcomes().fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    @Test func aDoubleTapReportsOneGestureOfTwoTaps() async {
        let (monitor, timer, outcomes) = watching()

        tap(3, at: 0, through: monitor)
        tap(3, at: 0.2, through: monitor)
        while timer.setFor != nil { timer.fire() }

        #expect(outcomes().taps.count == 2)
        #expect(outcomes().fired == [Gesture.taps(fingers: 3, count: 2)])
    }

    @Test func theTimerIsWoundForTheDeadlineLessTheReadThatMovedIt() throws {
        let (monitor, timer, _) = watching()

        monitor.read([down(1), down(2), down(3)], at: 10)

        // Touch 3 is still down and could still join, so the group owes its settling.
        monitor.read([up(1), up(2), down(3)], at: 10.070)
        #expect(abs(try #require(timer.setFor) - together) < 1e-9)

        // With the pad clear the group settles as it lifts, so the gesture is what is owed.
        monitor.read([up(3)], at: 10.100)
        #expect(abs(try #require(timer.setFor) - interval) < 1e-9)
    }

    @Test func nothingOwedCancelsTheTimer() {
        let (monitor, timer, _) = watching()

        monitor.read([down(1)], at: 0)

        #expect(timer.setFor == nil)
    }

    /// A `Timer` cannot take a negative delay.
    @Test func aReadLongPastADeadlineSettlesItAndLeavesNothingWound() {
        let (monitor, timer, outcomes) = watching()

        monitor.read([down(1), down(2)], at: 0)
        monitor.read([up(1), up(2)], at: 0.070)
        monitor.read([], at: 5)

        #expect(outcomes().taps.map(\.fingers) == [2])
        #expect(outcomes().fired == [Gesture.taps(fingers: 2, count: 1)])
        #expect(timer.setFor == nil)
    }

    /// The timer first, then the report: the deadline is not the code hung off a report to delay.
    @Test func theTimerIsWoundBeforeAnythingIsReported() async {
        let timer = HandWoundClock()
        var woundWhenReported: [TimeInterval?] = []
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: timer,
            report: { _ in woundWhenReported.append(timer.setFor) }
        )

        tap(3, at: 0, through: monitor)
        timer.fire()

        #expect(woundWhenReported.first??.isFinite == true)
    }

    // MARK: - The readings

    @Test func thePendingGestureFollowsTheTaps() {
        let (monitor, timer, _) = watching()

        #expect(monitor.pending == nil)

        tap(3, at: 0, through: monitor)
        #expect(monitor.pending?.gesture == Gesture.taps(fingers: 3, count: 1))

        timer.fire()
        #expect(monitor.pending == nil)
    }

    @Test func anInstantCrossesIntoTheCallersClock() throws {
        let (monitor, _, _) = watching()

        tap(3, at: 500, through: monitor)

        let fires = try #require(monitor.pending?.fires)
        #expect(monitor.date(of: fires).timeIntervalSinceNow > interval - 1)
        #expect(monitor.date(of: fires).timeIntervalSinceNow < interval + 1)
    }

    @Test func theSameInstantCrossesToTheSameDateAcrossReads() {
        let (monitor, _, _) = watching()
        let started = Date()

        monitor.read([down(1)], at: 500)
        let first = monitor.date(of: 501)
        monitor.read([down(1)], at: Instant(500) + Date().timeIntervalSince(started))

        #expect(monitor.date(of: 501) == first)
    }

    /// The line itself is `AnchorTests`'.
    @Test func thePairIsKeptUpToTheToleranceAndReReadPastIt() {
        let (monitor, _, _) = watching()
        let tolerance = Anchor.tolerance

        monitor.read([down(1)], at: 500)
        let first = monitor.date(of: 501)

        monitor.read([down(1)], at: Instant(500) + tolerance / 2)
        #expect(monitor.date(of: 501) == first)

        monitor.read([down(1)], at: Instant(500) + tolerance * 2)
        #expect(monitor.date(of: 501).timeIntervalSince(first) < -tolerance)
        #expect(abs(monitor.date(of: 501).timeIntervalSinceNow - (1 - tolerance * 2)) < 0.01)
    }

    @Test func anInstantBeforeAnyReadCrossesToNow() {
        let (monitor, _, _) = watching()

        #expect(abs(monitor.date(of: 900).timeIntervalSinceNow) < 1)
    }

    // MARK: - A break in the stream

    /// A break needs no answer: synthesising the missing lifts would read a resting hand as a tap.
    @Test func contactsStrandedByABreakInTheStreamFireNothing() {
        let (monitor, timer, outcomes) = watching()

        monitor.read([down(1), down(2), down(3)], at: 0)
        monitor.read([], at: 60)

        #expect(outcomes().isEmpty)
        #expect(timer.setFor == nil)
    }

    @Test func replacingTheThresholdsReachesTheRunningEngine() async {
        let (monitor, timer, outcomes) = watching()
        var strict = Thresholds()
        strict.tapWindow = 0.020

        monitor.set(thresholds: strict)
        tap(3, at: 0, through: monitor)
        while timer.setFor != nil { timer.fire() }

        // Seventy milliseconds is now a hold rather than a tap.
        #expect(outcomes().taps.isEmpty)
    }

    @Test func replacingTheThresholdsLeavesAWoundTimerStanding() throws {
        let (monitor, timer, _) = watching()

        tap(3, at: 0, through: monitor)
        let wound = try #require(timer.setFor)
        monitor.set(thresholds: Thresholds())

        #expect(timer.setFor == wound)
    }
}

/// Written again rather than shared: two test targets cannot see each other.
extension [Outcome] {
    var taps: [Stroke] {
        compactMap { if case let .accepted(tap, _) = $0 { tap } else { nil } }
    }

    var fired: [Gesture] {
        compactMap { if case let .fired(gesture, _) = $0 { gesture } else { nil } }
    }
}
