import AppKit
import Clocks
import Foundation
import Testing
import Recognition

@testable import Trackpads

private let interval = Thresholds().multiTapInterval!
private let together = Thresholds().togetherInterval

/// The clock wound by hand: it never fires on its own, so a test chooses when it comes round.
@MainActor
private final class HandWoundClock: Scheduling {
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

private func down(_ touch: Int, at x: Double = 20, on trackpad: Int = 1) -> Touch {
    Touch(
        identity: touch, trackpad: trackpad, point: size.point(of: Position(x: x, y: 20)),
        phase: .began, size: size
    )
}

private func up(_ touch: Int, at x: Double = 20, on trackpad: Int = 1) -> Touch {
    Touch(
        identity: touch, trackpad: trackpad, point: size.point(of: Position(x: x, y: 20)),
        phase: .ended, size: size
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
    private static let aPress = Press(button: 0, clicks: 1, flags: 0)

    private static let pastTheDrift = 20 + Thresholds().drift.value + 4

    private func watching(
        clock: HandWoundClock = HandWoundClock(), thresholds: Thresholds = Thresholds()
    ) -> (TrackpadMonitor, HandWoundClock, () -> [GestureEvent]) {
        // Boxed, so the closure and the reading below see the same array.
        var passedOn: [GestureEvent] = []
        let monitor = TrackpadMonitor(
            thresholds: thresholds, clock: clock, onGestureEvent: { passedOn.append($0) }
        )
        return (monitor, clock, { passedOn })
    }

    @Test func droppingTheTrackpadNumbersLetsGoOfEverythingOnTheGlass() {
        let (monitor, _, passedOn) = watching()

        monitor.read((1 ... 3).map { down($0) }, at: 0)
        monitor.read((1 ... 3).map { down($0, at: Self.pastTheDrift) }, at: 0.1)
        monitor.stop()

        #expect(monitor.strokes.isEmpty)
        #expect(passedOn().tapped.isEmpty)
    }

    /// Nothing else would wake the engine when the wait is over.
    @Test func aTrackpadThatLeftLetsGoOfWhatItHeldOnceTheOthersHaveReported() {
        let (monitor, timer, passedOn) = watching()

        monitor.read((1 ... 3).map { down($0, on: 2) }, at: 0)
        monitor.read((1 ... 3).map { down($0, at: Self.pastTheDrift, on: 2) }, at: 0.1)
        monitor.hear(.disconnected, at: nil)
        timer.fire()

        #expect(monitor.strokes.isEmpty)
        #expect(passedOn().tapped.isEmpty)
    }

    /// A thumb resting since before the fingers landed is no part of what scrolled or pressed.
    @Test func eachReportTellsTheFilterTheFingersThatLandedLast() {
        let (monitor, _, _) = watching()

        monitor.read([down(1)], at: 0)
        monitor.read([down(1), down(2), down(3), down(4)], at: 1)

        #expect(monitor.filter.fingersDown == 3)
    }

    /// Told anything else, a press before the next report would reach macOS while the engine
    /// clicked it too.
    @Test func aGapTellsTheFilterNothingIsDown() {
        let (monitor, _, _) = watching()

        monitor.read((1 ... 3).map { down($0) }, at: 0)
        monitor.hear(.gap, at: nil)

        #expect(monitor.filter.fingersDown == 0)
    }

    @Test func newThresholdsTellTheFilter() {
        var unguardedThresholds = Thresholds()
        unguardedThresholds.palmGuard = nil
        let (monitor, _, _) = watching(thresholds: unguardedThresholds)
        let brush = Touch(
            identity: 1, trackpad: 1, point: size.point(of: Position(x: 78, y: 2)), phase: .moved,
            size: size)

        monitor.read([brush], at: 0)
        let unguarded = monitor.filter.fingersDown
        var guarded = Thresholds()
        guarded.palmGuard = PalmGuard(width: 7)
        monitor.set(thresholds: guarded)

        #expect(unguarded == 1)
        #expect(monitor.filter.fingersDown == 0)
    }

    /// Fingers left counted would keep the tap on and take the next press.
    @Test func timeThatLetsTheFingersGoTellsTheFilter() {
        let (monitor, timer, _) = watching()

        monitor.read((1 ... 3).map { down($0, on: 2) }, at: 0)
        monitor.hear(.disconnected, at: nil)
        let beforeTheSweep = monitor.filter.fingersDown
        timer.fire()

        #expect(beforeTheSweep == 3)
        #expect(monitor.filter.fingersDown == 0)
    }

    @Test func theClaimsReachTheFilter() {
        let (monitor, _, _) = watching()
        let claims = Claims(scrolls: [3], presses: [4, 5])

        monitor.claims = claims

        #expect(monitor.claims == claims)
        #expect(monitor.filter.claims == claims)
    }

    @Test func everyGestureEventReachesTheOneClosure() async {
        let (monitor, timer, passedOn) = watching()

        tap(3, at: 0, through: monitor)
        timer.fire()

        #expect(passedOn().tapped.map(\.fingers) == [3])
    }

    @Test func aTapBecomesAGestureWhenTheTimerFires() async {
        let (monitor, timer, passedOn) = watching()

        tap(3, at: 0, through: monitor)
        timer.fire()
        timer.fire()

        #expect(passedOn().fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    @Test func aDoubleTapIsOneGestureOfTwoTaps() async {
        let (monitor, timer, passedOn) = watching()

        tap(3, at: 0, through: monitor)
        tap(3, at: 0.2, through: monitor)
        while timer.setFor != nil { timer.fire() }

        #expect(passedOn().tapped.count == 2)
        #expect(passedOn().fired == [Gesture.tap(fingers: 3, count: 2)])
    }

    /// Passed on inside the call that read the release, so it never arrives behind a later event.
    @Test func aPressIsAClickOfThatManyFingersAtItsRelease() {
        let (monitor, _, passedOn) = watching()

        monitor.read([down(1), down(2), down(3)], at: 0)
        monitor.hear(.pressed(Self.aPress), at: 0.01)
        #expect(passedOn().isEmpty)

        monitor.hear(.released, at: 0.4)

        #expect(passedOn().fired == [Gesture.click(fingers: 3)])
    }

    /// Heard with two fingers it reached macOS as a secondary click; the third finger's report
    /// makes it a click of three, which run as well would be two actions for one press.
    @Test func aPressMacOSWasShownFiresNoClaimedClick() {
        let (monitor, _, passedOn) = watching()
        monitor.claims = Claims(presses: [3])

        monitor.read([down(1, at: 20), down(2, at: 40)], at: 0.4)
        monitor.hear(.pressed(Self.aPress), at: 0.5)
        monitor.read([down(1, at: 20), down(2, at: 40), down(3, at: 60)], at: 0.499_9)
        monitor.hear(.released, at: 0.7)

        #expect(passedOn().fired.isEmpty)
        #expect(passedOn().contains { if case .clicked = $0 { true } else { false } })
    }

    @Test func aPressTheFilterTookFiresItsClick() {
        let (monitor, _, passedOn) = watching()
        monitor.claims = Claims(presses: [3])

        monitor.read([down(1, at: 20), down(2, at: 40)], at: 0.4)
        monitor.hear(.pressed(Self.aPress), at: 0.5, taken: true)
        monitor.read([down(1, at: 20), down(2, at: 40), down(3, at: 60)], at: 0.499_9)
        monitor.hear(.released, at: 0.7, taken: true)

        #expect(passedOn().fired == [Gesture.click(fingers: 3)])
    }

    /// On a count whose presses and scrolls are taken, as Middle Drag takes them, a press that
    /// moves is the drag: it begins a move and fires no click for the app to post. Its swipe is
    /// the app's to hold back.
    @Test func aTakenPressThatMovesBeginsAMoveAndFiresNoClick() {
        let (monitor, _, passedOn) = watching()
        monitor.claims = Claims(scrolls: [3], presses: [3])

        monitor.read((1 ... 3).map { down($0, at: Double(20 * $0)) }, at: 0.4)
        monitor.hear(.pressed(Self.aPress), at: 0.45, taken: true)
        monitor.read((1 ... 3).map { down($0, at: Double(20 * $0) + 8) }, at: 0.5)
        monitor.hear(.released, at: 0.7, taken: true)

        #expect(!passedOn().fired.contains(.click(fingers: 3)))
        #expect(passedOn().contains { if case .began(.move(fingers: 3), _, _, _) = $0 { true } else { false } })
    }

    @Test func aPressTheFilterTookFiresItsClickWhenTheSensorHearsItsRelease() {
        let (monitor, _, passedOn) = watching()
        monitor.claims = Claims(presses: [3])

        monitor.read([down(1), down(2, at: 40), down(3, at: 60)], at: 0.4)
        monitor.hear(.pressed(Self.aPress), at: 0.5, taken: true)
        monitor.hear(.released, at: 0.7, taken: false)

        #expect(passedOn().fired == [Gesture.click(fingers: 3)])
    }

    @Test func aPressMacOSWasShownStillFiresAClickNothingClaims() {
        let (monitor, _, passedOn) = watching()
        monitor.claims = Claims(presses: [3])

        monitor.read([down(1, at: 20), down(2, at: 40)], at: 0)
        monitor.hear(.pressed(Self.aPress), at: 0.5)
        monitor.hear(.released, at: 0.7)

        #expect(passedOn().fired == [Gesture.click(fingers: 2)])
    }

    @Test func everyTrackpadEventIsHandedOnAsItWasSaid() {
        var heard: [(TrackpadEvent?, Instant)] = []
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(),
            watch: { said, at in heard.append((said, at)) }, onGestureEvent: { _ in }
        )
        let other = Press(button: 0, clicks: 2, flags: 0)

        monitor.hear(.pressed(Self.aPress), at: 0.01)
        monitor.hear(.released, at: 0.2)
        monitor.hear(.pressed(other), at: 0.5)

        #expect(heard.map(\.0) == [.pressed(Self.aPress), .released, .pressed(other)])
        #expect(heard.map(\.1) == [0.01, 0.2, 0.5])
    }

    /// A watcher reading the glass inside the call must see what that one event did, and a
    /// recording must take the touches before the gestures they led to.
    @Test func everyTrackpadEventIsHandedOnOnceTheEngineHasReadIt() {
        var seen: [[Contact.ID]] = []
        var order: [String] = []
        weak var watched: TrackpadMonitor?
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(),
            watch: { _, _ in
                seen.append(watched?.strokes.flatMap(\.contacts).map(\.id) ?? [])
                order.append("heard")
            },
            onGestureEvent: { _ in order.append("passed on") }
        )
        watched = monitor

        monitor.read([down(1)], at: 0)
        monitor.read([down(1), down(2, at: 40)], at: 0.01)
        monitor.read([up(1), up(2, at: 40)], at: 0.05)

        #expect(seen.map(\.count) == [1, 2, 0])
        #expect(order.suffix(2) == ["heard", "passed on"])
    }

    @Test func aDeadlineIsWatchedAtItsInstantWithTheGlassItLeft() throws {
        let timer = HandWoundClock()
        var watched: [(said: TrackpadEvent?, at: Instant, contacts: Int)] = []
        weak var monitorRead: TrackpadMonitor?
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: timer,
            watch: { said, at in
                watched.append((said, at, monitorRead?.strokes.flatMap(\.contacts).count ?? -1))
            },
            onGestureEvent: { _ in }
        )
        monitorRead = monitor

        // A resting finger keeps the lifted one able to come back, so its stroke settles a dropout
        // interval after the lift.
        monitor.read([down(9, at: 120)], at: 0)
        monitor.read([down(9, at: 120), down(1)], at: 1.0)
        monitor.read([down(9, at: 120), up(1)], at: 1.05)
        let deadline = try #require(timer.setFor).advanced(by: 1.05)
        timer.fire()

        let last = try #require(watched.last)
        #expect(last.said == nil)
        #expect(last.at == Instant(deadline))
        #expect(last.contacts == 1)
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
    @Test func aReportLongPastADeadlineSettlesItAndLeavesNothingWound() {
        let (monitor, timer, passedOn) = watching()

        monitor.read([down(1), down(2)], at: 0)
        monitor.read([up(1), up(2)], at: 0.070)
        monitor.read([down(3)], at: 5)

        #expect(passedOn().tapped.map(\.fingers) == [2])
        #expect(passedOn().fired == [Gesture.tap(fingers: 2, count: 1)])
        #expect(timer.setFor == nil)
    }

    /// The deadline is not the app's gesture code to delay.
    @Test func theTimerIsWoundBeforeAnythingIsPassedOn() async {
        let timer = HandWoundClock()
        var woundWhenPassedOn: [TimeInterval?] = []
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: timer,
            onGestureEvent: { _ in woundWhenPassedOn.append(timer.setFor) }
        )

        tap(3, at: 0, through: monitor)
        timer.fire()

        #expect(woundWhenPassedOn.first??.isFinite == true)
    }

    @Test func thePendingGestureFollowsTheTaps() {
        let (monitor, timer, _) = watching()

        #expect(monitor.pending == nil)

        tap(3, at: 0, through: monitor)
        #expect(monitor.pending?.gesture == Gesture.tap(fingers: 3, count: 1))

        timer.fire()
        #expect(monitor.pending == nil)
    }

    @Test func anInstantCrossesIntoTheCallersClock() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var now = start
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(), now: { now }, onGestureEvent: { _ in }
        )

        monitor.read((1 ... 3).map { down($0) }, at: 500)
        now += 0.070
        monitor.read((1 ... 3).map { up($0) }, at: 500.070)

        let fires = try #require(monitor.pending?.fires)
        #expect(monitor.date(of: fires) == start.addingTimeInterval(fires - 500))
    }

    @Test func theSameInstantCrossesToTheSameDateAcrossReads() {
        var now = Date(timeIntervalSinceReferenceDate: 0)
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(), now: { now }, onGestureEvent: { _ in }
        )

        monitor.hear(.touches([]), at: 500)
        let first = monitor.date(of: 501)
        // A hair later on both clocks, the reader's a little behind from a report's latency.
        now += 0.010
        monitor.hear(.touches([]), at: 500.020)

        #expect(monitor.date(of: 501) == first)
    }

    /// The line itself is `AnchorTests`'.
    @Test func thePairIsKeptUpToTheToleranceAndReReadPastIt() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(), now: { start }, onGestureEvent: { _ in }
        )
        let tolerance = Anchor.tolerance

        monitor.hear(.touches([]), at: 500)
        let first = monitor.date(of: 501)

        monitor.hear(.touches([]), at: Instant(500) + tolerance / 2)
        #expect(monitor.date(of: 501) == first)

        monitor.hear(.touches([]), at: Instant(500) + tolerance * 2)
        let reRead = monitor.date(of: 501).timeIntervalSince(start)
        #expect(abs(reRead - (1 - tolerance * 2)) < 1e-9)
    }

    @Test func anUnstampedEventIsPlacedThroughThePair() {
        var now = Date(timeIntervalSinceReferenceDate: 0)
        var placed: [Instant] = []
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(), now: { now },
            watch: { _, time in placed.append(time) }, onGestureEvent: { _ in }
        )

        monitor.hear(.touches([]), at: 500)
        let first = monitor.date(of: 501)
        now += 1
        monitor.hear(.disconnected, at: nil)

        #expect(placed == [500, 501])
        #expect(monitor.date(of: 501) == first)
    }

    /// The stream's clock stops while the Mac sleeps and the reader's runs on: converted through
    /// the pair, a trackpad disconnecting on waking would land a night ahead, and the engine would
    /// read every later report at that instant.
    @Test func anUnstampedEventAfterASleepIsPlacedNoLaterThanTheStream() {
        var now = Date(timeIntervalSinceReferenceDate: 0)
        var placed: [Instant] = []
        var passedOn: [GestureEvent] = []
        let timer = HandWoundClock()
        let workspace = NotificationCenter()
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: timer, now: { now }, workspace: workspace,
            watch: { _, time in placed.append(time) }, onGestureEvent: { passedOn.append($0) }
        )

        monitor.hear(.touches([]), at: 500)
        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
        now += 12 * 60 * 60
        monitor.hear(.disconnected, at: nil)
        tap(1, at: 501, through: monitor)
        while timer.setFor != nil { timer.fire() }

        #expect(placed.prefix(2) == [500, 500])
        #expect(passedOn.tapped.map(\.fingers) == [1])
        #expect(passedOn.allSatisfy { $0.at < 502 })
    }

    @Test func anInstantBeforeAnyReadCrossesToNow() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: HandWoundClock(), now: { start }, onGestureEvent: { _ in }
        )

        #expect(monitor.date(of: 900) == start)
    }

    @Test func replacingTheThresholdsReachesTheRunningEngine() async {
        let (monitor, timer, passedOn) = watching()
        var strict = Thresholds()
        strict.tapWindow = 0.020

        monitor.set(thresholds: strict)
        tap(3, at: 0, through: monitor)
        while timer.setFor != nil { timer.fire() }

        // Seventy milliseconds is now a hold rather than a tap.
        #expect(passedOn().tapped.isEmpty)
    }

    /// A timer left for the old deadline would answer late.
    @Test func replacingTheThresholdsWindsTheTimerForTheNewDeadline() {
        // The reader's clock stands still, so the timer is wound from the hand's own lift.
        let timer = HandWoundClock()
        let monitor = TrackpadMonitor(
            thresholds: Thresholds(), clock: timer, now: { Date(timeIntervalSinceReferenceDate: 0) },
            onGestureEvent: { _ in })
        monitor.read((1 ... 3).map { down($0) }, at: 0)
        monitor.read((1 ... 3).map { up($0) }, at: 1)
        // Loosely, because the delay is the difference of two instants.
        #expect(abs((timer.setFor ?? 0) - Recogniser.dropoutInterval) < 1e-9)

        var patient = Thresholds()
        patient.tapWindow = 2
        monitor.set(thresholds: patient)

        #expect(timer.setFor == 0)
    }
}

extension TrackpadMonitor {
    func read(_ touches: [Touch], at time: Instant) {
        hear(.touches(touches), at: time)
    }
}

/// Written again rather than shared: two test targets cannot see each other.
extension [GestureEvent] {
    var tapped: [Stroke] {
        compactMap { if case let .tapped(tap, _) = $0 { tap } else { nil } }
    }

    var fired: [Gesture] {
        compactMap { if case let .fired(gesture, _) = $0 { gesture } else { nil } }
    }
}
