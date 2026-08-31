import Clocks
import Foundation
import Testing

@testable import Trackpads

/// A sensor that starts only when told it may, and remembers being stopped.
@MainActor
final class FakeSensor {
    var canStart: Bool
    private(set) var stops = 0

    init(canStart: Bool) {
        self.canStart = canStart
    }

    func start() -> Bool { canStart }
    func stop() { stops += 1 }
}

/// Whether the app may create a tap at all, as a value a test can move.
@MainActor
final class Allowed {
    var isAllowed: Bool

    init(_ isAllowed: Bool) { self.isAllowed = isAllowed }
}

@MainActor
@Suite struct ListeningTests {
    /// Builds the trio under test and makes the first attempt, as the app does.
    private func listening(
        canStart: Bool
    ) -> (listening: Listening, sensor: FakeSensor, clock: HandWoundClock) {
        let sensor = FakeSensor(canStart: canStart)
        let retry = HandWoundClock()
        let listening = Listening(start: { sensor.start() }, stop: { sensor.stop() }, clock: retry)
        listening.attempt()
        return (listening, sensor, retry)
    }

    // MARK: - Starting, and retrying until it can

    @Test func aSourceThatStartsIsListeningAndSchedulesNothing() {
        let (listening, _, retry) = listening(canStart: true)

        #expect(listening.isListening)
        #expect(retry.seconds == nil)
    }

    /// The caller starts the tap, which keeps it out until everything a notice fans out to exists.
    @Test func constructingOneDoesNotStartTheSource() {
        let sensor = FakeSensor(canStart: true)

        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock())

        #expect(!listening.isListening)
    }

    /// A tap that will not start is not a permission problem: this retry is for a start that
    /// failed.
    @Test func aSourceThatCannotStartIsRetried() {
        let (listening, _, retry) = listening(canStart: false)

        #expect(!listening.isListening)
        #expect(retry.seconds == 1)
    }

    @Test func aSourceThatStartsOnALaterAttemptIsListening() async {
        let (listening, sensor, retry) = listening(canStart: false)

        sensor.canStart = true
        await retry.fire()

        #expect(listening.isListening)
        #expect(retry.seconds == nil)
    }

    @Test func constructingAlreadyOffAttemptsNothing() {
        let sensor = FakeSensor(canStart: true)
        let retry = HandWoundClock()

        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: retry, isOn: false)
        listening.attempt()

        #expect(!listening.isListening)
        #expect(retry.seconds == nil)
    }

    // MARK: - The switch, which is off on purpose rather than failing

    @Test func switchingOffStopsTheSource() {
        let (listening, sensor, _) = listening(canStart: true)

        listening.isOn = false

        #expect(!listening.isListening)
        #expect(sensor.stops == 1)
    }

    /// Left running, the retry would start the sensor again: off has to mean off.
    @Test func switchingOffWhileRetryingStopsTheRetryToo() async {
        let (listening, sensor, retry) = listening(canStart: false)

        listening.isOn = false
        sensor.canStart = true
        await retry.fire()

        #expect(retry.seconds == nil)
        #expect(!listening.isListening)
    }

    /// The menu asks on every opening; on a deliberately-off app that must do nothing, or the menu
    /// is a second on-switch nobody chose.
    @Test func attemptingWhileOffDoesNothing() {
        let (listening, _, retry) = listening(canStart: true)
        listening.isOn = false

        listening.attempt()

        #expect(!listening.isListening)
        #expect(retry.seconds == nil)
    }

    @Test func switchingBackOnStartsListeningAgain() {
        let (listening, _, _) = listening(canStart: true)
        listening.isOn = false

        listening.isOn = true

        #expect(listening.isListening)
    }

    @Test func settingTheSwitchToWhatItAlreadyIsChangesNothing() {
        let (listening, sensor, _) = listening(canStart: true)

        listening.isOn = true

        #expect(listening.isListening)
        #expect(sensor.stops == 0)
    }

    // MARK: - A tap the app may not create

    /// Creating a tap in a process macOS has granted nothing raises the Input Monitoring prompt,
    /// which the app never asks for.
    @Test func anAppThatMayNotStartCreatesNoTap() {
        let sensor = FakeSensor(canStart: true)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isAllowed: { false })

        listening.attempt()

        #expect(!listening.isListening)
    }

    /// A refusal is not a failure: a clock would ask every second for something that cannot happen
    /// until somebody moves a switch.
    @Test func aTapThatMayNotStartIsNotRetried() {
        let retry = HandWoundClock()
        let listening = Listening(
            start: { true }, stop: {}, clock: retry, isAllowed: { false })

        listening.attempt()

        #expect(retry.seconds == nil)
    }

    /// Switching the app on calls `attempt`, so it must not create the tap the rule forbids.
    @Test func switchingOnWhileNotAllowedStartsNothing() {
        let sensor = FakeSensor(canStart: true)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isOn: false, isAllowed: { false })

        listening.isOn = true

        #expect(!listening.isListening)
    }

    @Test func aRetryStopsIfThePermissionGoesWhileItIsRunning() async {
        let allowed = Allowed(true)
        let retry = HandWoundClock()
        let listening = Listening(
            start: { false }, stop: {}, clock: retry, isAllowed: { allowed.isAllowed })
        listening.attempt()
        #expect(retry.seconds == 1)

        allowed.isAllowed = false
        await retry.fire()

        #expect(retry.seconds == nil)
    }

    @Test func aGrantStartsTheTapThatWasRefused() {
        let allowed = Allowed(false)
        let sensor = FakeSensor(canStart: true)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isAllowed: { allowed.isAllowed })
        listening.attempt()

        allowed.isAllowed = true
        listening.permissionGranted()

        #expect(listening.isListening)
        #expect(sensor.stops == 0, "there was no tap to replace")
    }

    // MARK: - A tap keeps the permission it was created under

    /// A tap keeps the permission it was created under, so hearing of a grant means building a new
    /// one.
    @Test func aGrantReplacesTheTap() {
        let (listening, sensor, _) = listening(canStart: true)

        listening.permissionGranted()

        #expect(sensor.stops == 1)
        #expect(listening.isListening)
    }

    @Test func aGrantWhileSwitchedOffStartsNothing() {
        let (listening, sensor, _) = listening(canStart: true)
        listening.isOn = false
        let stopsBefore = sensor.stops

        listening.permissionGranted()

        #expect(!listening.isListening)
        #expect(sensor.stops == stopsBefore)
    }

    /// A first launch with the permission missing leaves the tap uncreated, so the grant is the
    /// only thing that will ever start it.
    @Test func aGrantStartsATapThatWasNeverAttempted() {
        let sensor = FakeSensor(canStart: true)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock())

        listening.permissionGranted()

        #expect(listening.isListening)
        #expect(sensor.stops == 0, "there was no tap to replace")
    }

    @Test func aGrantWhileRetryingReplacesNothing() {
        let (listening, sensor, retry) = listening(canStart: false)

        listening.permissionGranted()

        #expect(sensor.stops == 0)
        #expect(retry.seconds == 1)
    }
}
