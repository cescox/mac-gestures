import Foundation
import Testing
import Authoring
import Frames
import Recogniser
import Scoring

@testable import TrackpadMonitor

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

    func fire() {
        let ring = pending
        cancel()
        ring?()
    }
}

@MainActor
final class Reported {
    private(set) var recognitions: [Recognition] = []

    func report(_ recognition: Recognition) {
        recognitions.append(recognition)
    }

    var gestures: [Gesture] { recognitions.gestures }
    var lastAt: TimeInterval? { recognitions.last?.time }
}

/// The monitor as the app runs it: frames in, recognitions out, the alarm wound for what is owed.
///
/// Nothing waits on a run loop: the monitor winds the alarm and the test rings it.
@MainActor
@Suite struct TrackpadMonitorTests {
    // MARK: - The one invariant `LivePad` depends on structurally

    /// A drawing subscriber's state must reflect the lift frame by the time `.tapAccepted` reaches
    /// it, or its position freezes late; subscribe order alone does not guarantee that.
    @Test func aTemporarySubscriberSeesTheFrameBeforeTheRecognitionFires() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        var tapping = Tapping()
        let tapped = tapping.tap(3, at: 0)
        monitor.ingest(tapped.landing)

        var framesSeen: [Frame] = []
        var sawFrameBeforeRecognition = false
        _ = monitor.subscribe(
            frame: { framesSeen.append($0) },
            recognition: { recognition in
                guard case .tapAccepted = recognition.outcome else { return }
                sawFrameBeforeRecognition = framesSeen.contains { $0.time == tapped.lifting.time }
            }
        )

        monitor.ingest(tapped.lifting)

        #expect(sawFrameBeforeRecognition)
    }

    // MARK: - What a listener is told

    @Test func aListenerReceivesEveryFrame() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        var received: [Frame] = []
        _ = monitor.subscribe(frame: { received.append($0) })

        monitor.ingest(frame(at: 0, [down(1)]))
        monitor.ingest(frame(at: 1, [down(1)]))

        #expect(received.count == 2)
    }

    @Test func aListenerReceivesRecognitions() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()
        let tapped = tapping.tap(3, at: 0)

        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)

        #expect(reported.recognitions.acceptances.count == 1)
    }

    // MARK: - Dropping a subscription

    @Test func unsubscribingStopsDelivery() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        var received: [Frame] = []
        let token = monitor.subscribe(frame: { received.append($0) })

        monitor.ingest(frame(at: 0, [down(1)]))
        monitor.unsubscribe(token)
        monitor.ingest(frame(at: 1, [down(2)]))

        #expect(received.count == 1)
    }

    // MARK: - The order everyone is told in

    /// Subscribe order, always; `TrackpadMonitor.listeners` says why it may not vary.
    @Test func everyListenerIsToldInTheOrderItSubscribed() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        var told: [String] = []
        _ = monitor.subscribe(frame: { _ in told.append("first") })
        _ = monitor.subscribe(frame: { _ in told.append("second") })
        _ = monitor.subscribe(frame: { _ in told.append("third") })

        monitor.ingest(frame(at: 0, [down(1)]))

        #expect(told == ["first", "second", "third"])
    }

    // MARK: - Setting the alarm, and moving it

    /// Nothing arrives from an untouched trackpad, so the gesture is the alarm's to deliver.
    @Test func aTapBecomesAGestureWhenTheAlarmGoesOff() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0)
        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)
        #expect(reported.gestures.isEmpty)

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(reported.lastAt == tapped.lifting.time + interval)
    }

    /// The tap sits far from zero on purpose: a delay measured from a process clock would be off.
    @Test func theAlarmIsSetForTheDeadlineLessTheFrameThatMovedIt() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 12_345.5)
        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)

        #expect(alarm.setFor == (tapped.lifting.time + interval) - tapped.lifting.time)
    }

    /// Re-wound after every frame: a landing opens a cohort with its own deadline, the lift
    /// replaces it.
    @Test func everyFrameMovesTheAlarmToWhateverFallsDueNext() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        var tapping = Tapping()

        let first = tapping.tap(3, at: 0)
        monitor.ingest(first.landing)
        monitor.ingest(first.lifting)

        let second = tapping.tap(3, at: 0.150)
        monitor.ingest(second.landing)
        // The gesture from the first tap still falls due before the new cohort reaches the tap
        // window.
        #expect(alarm.setFor == (first.lifting.time + interval) - second.landing.time)

        monitor.ingest(second.lifting)
        #expect(alarm.setFor == (second.lifting.time + interval) - second.lifting.time)
    }

    /// The alarm is wound before any listener is told; listener work must not delay the deadline.
    /// Read inside a recognition closure, the only place the two orders differ.
    @Test func theAlarmIsWoundBeforeAnyListenerIsTold() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        var woundFor: TimeInterval?
        _ = monitor.subscribe(recognition: { _ in woundFor = alarm.setFor })
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0)
        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)

        #expect(woundFor == interval)
    }

    // MARK: - Taps counted into gestures

    @Test func aDoubleTapReportsTwoTapsRatherThanTwoSingles() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let first = tapping.tap(3, at: 0)
        let second = tapping.tap(3, at: 0.150)
        for frame in [first.landing, first.lifting, second.landing, second.lifting] {
            monitor.ingest(frame)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 2)])
    }

    @Test func aFiveTapBurstReportsFiveTaps() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        for tap in 0 ..< 5 {
            let tapped = tapping.tap(3, at: Double(tap) * 0.150)
            monitor.ingest(tapped.landing)
            monitor.ingest(tapped.lifting)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 5)])
    }

    // MARK: - Several trackpads

    /// Pooled, these five contacts would read as a five-finger tap nobody made.
    @Test func contactsOnTwoTrackpadsNeverJoinTheSameTap() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let onFirst = tapping.tap(2, at: 0, on: 1)
        let onSecond = tapping.tap(3, at: 0, on: 2)
        for frame in [onFirst.landing, onSecond.landing, onFirst.lifting, onSecond.lifting] {
            monitor.ingest(frame)
        }

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 2, taps: 1), Gesture(fingers: 3, taps: 1)])
    }

    /// A wake settles only what fell due then, so the alarm must be set again for what is owed
    /// next.
    @Test func aWakeThatLeavesADeadlineStandingSetsTheAlarmAgain() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let onFirst = tapping.tap(3, at: 0, on: 1)
        let onSecond = tapping.tap(4, at: 0.100, on: 2)
        for frame in [onFirst.landing, onFirst.lifting, onSecond.landing, onSecond.lifting] {
            monitor.ingest(frame)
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
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0, on: 1)
        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)

        monitor.ingest(frame(at: tapped.lifting.time + interval + 0.050, on: 2, [down(99)]))

        #expect(alarm.setFor == 0)

        alarm.fire()

        #expect(reported.gestures == [Gesture(fingers: 3, taps: 1)])
    }

    // MARK: - What the alarm still owes, and what ends it

    /// A departed trackpad's numbering is dropped, and nothing can be owed to it.
    @Test func trackpadsForgottenStopsThePendingWake() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0)
        monitor.ingest(tapped.landing)
        monitor.ingest(tapped.lifting)
        #expect(alarm.setFor != nil)

        monitor.notice(.trackpadsForgotten)

        #expect(alarm.setFor == nil)
        #expect(reported.gestures.isEmpty)
    }

    /// A hand that lands and stays is refused at the tap window with nothing further arriving.
    @Test func aHandStillOnTheGlassIsWokenForAtTheTapWindow() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)

        monitor.ingest(frame(at: 0, [down(1), down(2), down(3)]))

        #expect(alarm.setFor == Thresholds().tapWindow)

        alarm.fire()

        #expect(reported.recognitions.refusals.map(\.reason) == [.neverLifted])
    }

    // MARK: - Who can still tap, for whoever draws it

    @Test func theCandidatesFollowTheFrames() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())

        monitor.ingest(frame(at: 0, [down(1), down(2)]))
        #expect(monitor.candidates.keys.map(\.value).sorted() == [1, 2])

        monitor.ingest(frame(at: 0.07, [up(1), up(2)]))
        #expect(monitor.candidates.isEmpty)
    }

    /// The frame sits far from zero so a close read off a process clock would be visibly wrong.
    @Test func aCandidatesCloseArrivesInTheCallersClock() throws {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())

        monitor.ingest(frame(at: 12_345.5, [down(1)]))

        let close = try #require(monitor.candidates[ContactNumber(value: 1)])
        #expect(abs(close.timeIntervalSinceNow - Thresholds().tapWindow) < 0.05)
    }

    /// A cohort times out with nothing arriving, so candidacy must end on the alarm or a resting
    /// hand's dots stay lit.
    @Test func theAlarmFiringOnARestingHandEndsItsCandidacies() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)

        monitor.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        #expect(!monitor.candidates.isEmpty)

        alarm.fire()

        #expect(monitor.candidates.isEmpty)
    }

    /// Forgetting answers with nothing, so clearing the kept copy is the one line `deliver` cannot
    /// write.
    @Test func trackpadsForgottenClearsTheCandidates() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())

        monitor.ingest(frame(at: 0, [down(1), down(2)]))
        monitor.notice(.trackpadsForgotten)

        #expect(monitor.candidates.isEmpty)
    }

    // MARK: - A gap in the stream, and what the engine must forget across it

    /// A contact kept across the gap would join the next cohort: a three-finger tap read as four,
    /// never accepted.
    @Test func aContactFromBeforeTheGapDoesNotJoinTheTapAfterIt() {
        let monitor = TrackpadMonitor(alarm: HandWoundAlarm())
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)

        monitor.ingest(frame(at: 0, [down(1)]))
        monitor.notice(.tapReenabled)

        // Numbers nobody has used, as the sensor hands out after a gap: it carries its count on.
        monitor.ingest(frame(at: 0.020, [down(2), down(3), down(4)]))
        monitor.ingest(frame(at: 0.090, [up(2), up(3), up(4)]))

        #expect(reported.recognitions.acceptances.map(\.fingers) == [3])
    }

    /// A cohort kept across the gap would report `.neverLifted` for a hand that did lift.
    @Test func aCohortFromBeforeTheGapIsNeverRefused() {
        let alarm = HandWoundAlarm()
        let monitor = TrackpadMonitor(alarm: alarm)
        let reported = Reported()
        _ = monitor.subscribe(recognition: reported.report)

        monitor.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        monitor.notice(.tapReenabled)

        #expect(alarm.setFor == nil)

        // Past the tap window, when a cohort still down is given up on.
        monitor.ingest(frame(at: 0.500, [down(4)]))

        #expect(reported.recognitions.refusals.isEmpty)
    }
}
