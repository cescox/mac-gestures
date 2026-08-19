import Foundation
import Testing
import Frames
import Scoring

@testable import Recogniser

private let interval = Thresholds().multiTapInterval

/// The alarm wound by hand: it records its delay and never fires on its own.
@MainActor
final class HandWoundAlarm: Alarm {
    private(set) var setFor: TimeInterval?
    private var pending: (() -> Void)?

    func ring(in delay: TimeInterval, _ fire: @escaping () -> Void) {
        setFor = delay
        pending = fire
    }

    func cancel() {
        setFor = nil
        pending = nil
    }

    /// Spent before it fires, so what the wiring sets during the wake is what a test reads.
    func fire() {
        let ring = pending
        cancel()
        ring?()
    }
}

@MainActor
final class Reported {
    private(set) var recognitions: [(recognition: Recognition, at: TimeInterval)] = []

    func report(_ recognition: Recognition, at time: TimeInterval) {
        recognitions.append((recognition, time))
    }

    var gestures: [Gesture] { recognitions.map(\.recognition).gestures }
    var lastAt: TimeInterval? { recognitions.last?.at }
}

/// The recogniser driven as the app drives it: the deadline is re-read after every call that can
/// move it.
@MainActor
@Suite struct WakingTests {
    // MARK: - Setting the alarm, and moving it

    /// Nothing arrives from an untouched trackpad, so the gesture is the alarm's to deliver.
    @Test func aTapBecomesAGestureWhenTheAlarmGoesOff() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0)
        waking.ingest(tapped.landing)
        waking.ingest(tapped.lifting)
        #expect(reported.gestures.isEmpty)

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(reported.lastAt == tapped.lifting.time + interval)
    }

    /// The tap sits far from zero on purpose: a delay measured from a process clock would be off.
    @Test func theAlarmIsSetForTheDeadlineLessTheFrameThatMovedIt() {
        let alarm = HandWoundAlarm()
        let waking = Waking(alarm: alarm, report: Reported().report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 12_345.5)
        waking.ingest(tapped.landing)
        waking.ingest(tapped.lifting)

        #expect(alarm.setFor == (tapped.lifting.time + interval) - tapped.lifting.time)
    }

    /// Re-read after every frame: a landing opens a cohort with a deadline of its own.
    @Test func everyFrameMovesTheAlarmToWhateverFallsDueNext() {
        let alarm = HandWoundAlarm()
        let waking = Waking(alarm: alarm, report: Reported().report)
        var tapping = Tapping()

        let first = tapping.tap(3, at: 0)
        waking.ingest(first.landing)
        waking.ingest(first.lifting)

        let second = tapping.tap(3, at: 0.150)
        waking.ingest(second.landing)
        // The gesture from the first tap still falls due before the new cohort reaches the tap
        // window.
        #expect(alarm.setFor == (first.lifting.time + interval) - second.landing.time)

        waking.ingest(second.lifting)
        #expect(alarm.setFor == (second.lifting.time + interval) - second.lifting.time)
    }

    // MARK: - Taps counted into gestures

    @Test func aDoubleTapReportsTwoTapsRatherThanTwoSingles() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let first = tapping.tap(3, at: 0)
        let second = tapping.tap(3, at: 0.150)
        for frame in [first.landing, first.lifting, second.landing, second.lifting] {
            waking.ingest(frame)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 2)])
    }

    @Test func aFiveTapBurstReportsFiveTaps() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        for tap in 0 ..< 5 {
            let tapped = tapping.tap(3, at: Double(tap) * 0.150)
            waking.ingest(tapped.landing)
            waking.ingest(tapped.lifting)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 5)])
    }

    // MARK: - Several trackpads

    /// Pooled, these five contacts would read as a five-finger tap nobody made.
    @Test func contactsOnTwoTrackpadsNeverJoinTheSameTap() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let onFirst = tapping.tap(2, at: 0, on: 1)
        let onSecond = tapping.tap(3, at: 0, on: 2)
        for frame in [onFirst.landing, onSecond.landing, onFirst.lifting, onSecond.lifting] {
            waking.ingest(frame)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 2, taps: 1), Gesture(fingers: 3, taps: 1)])
    }

    /// A wake settles only what fell due then, so the alarm must be set again for what is owed
    /// next.
    @Test func aWakeThatLeavesADeadlineStandingSetsTheAlarmAgain() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let onFirst = tapping.tap(3, at: 0, on: 1)
        let onSecond = tapping.tap(4, at: 0.100, on: 2)
        for frame in [onFirst.landing, onFirst.lifting, onSecond.landing, onSecond.lifting] {
            waking.ingest(frame)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(alarm.setFor == (onSecond.lifting.time + interval) - (onFirst.lifting.time + interval))

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1), Gesture(fingers: 4, taps: 1)])
    }

    /// Owed at once, not at a negative delay, which nothing would ever make.
    @Test func aFrameArrivingPastAnotherTrackpadsDeadlineAsksToBeWokenAtOnce() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0, on: 1)
        waking.ingest(tapped.landing)
        waking.ingest(tapped.lifting)

        waking.ingest(frame(at: tapped.lifting.time + interval + 0.050, on: 2, [down(99)]))

        #expect(alarm.setFor == 0)

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1)])
    }

    // MARK: - What the alarm still owes, and what ends it

    /// A departed trackpad's numbering is dropped, and nothing can be owed to it.
    @Test func forgettingTrackpadsStopsTheAlarm() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0)
        waking.ingest(tapped.landing)
        waking.ingest(tapped.lifting)
        #expect(alarm.setFor != nil)

        waking.forgetTrackpads()

        #expect(alarm.setFor == nil)
        #expect(reported.gestures.isEmpty)
    }

    /// A hand that lands and stays is refused at the tap window with nothing further arriving.
    @Test func aHandStillOnTheGlassIsWokenForAtTheTapWindow() {
        let alarm = HandWoundAlarm()
        let reported = Reported()
        let waking = Waking(alarm: alarm, report: reported.report)

        waking.ingest(frame(at: 0, [down(1), down(2), down(3)]))

        #expect(alarm.setFor == Thresholds().tapWindow)

        alarm.fire()

        #expect(reported.recognitions.map(\.recognition).refusals.map(\.reason) == [.neverLifted])
    }
}
