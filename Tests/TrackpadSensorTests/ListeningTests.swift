import Foundation
import Testing

@testable import TrackpadSensor

/// The retry wound by hand: it never fires on its own, so a test says when the next attempt
/// happens.
@MainActor
final class HandWoundRetry: Retry {
    private(set) var interval: TimeInterval?
    private var pending: (() -> Void)?

    func every(_ interval: TimeInterval, _ attempt: @escaping () -> Void) {
        self.interval = interval
        pending = attempt
    }

    func cancel() {
        interval = nil
        pending = nil
    }

    /// A repeating retry stays scheduled after firing, which is what makes "off cancels it" a claim
    /// worth testing rather than a tautology.
    func fire() {
        pending?()
    }
}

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

@MainActor
@Suite struct ListeningTests {
    /// Builds the trio under test and makes the first attempt, as the app does.
    private func listening(
        canStart: Bool
    ) -> (listening: Listening, sensor: FakeSensor, retry: HandWoundRetry) {
        let sensor = FakeSensor(canStart: canStart)
        let retry = HandWoundRetry()
        let listening = Listening(
            start: { sensor.start() },
            stop: { sensor.stop() },
            retry: retry
        )
        listening.attempt()
        return (listening, sensor, retry)
    }

    // MARK: - Starting, and retrying until it can

    @Test func aSourceThatStartsIsListeningAndSchedulesNothing() {
        let (listening, _, retry) = listening(canStart: true)

        #expect(listening.isListening)
        #expect(retry.interval == nil)
    }

    /// The caller starts the tap, which keeps it out until everything a notice fans out to exists.
    @Test func constructingOneDoesNotStartTheSource() {
        let sensor = FakeSensor(canStart: true)

        let listening = Listening(start: { sensor.start() }, stop: { sensor.stop() }, retry: HandWoundRetry())

        #expect(!listening.isListening)
    }

    /// Creating the tap is the only honest test of the permission after launch, so a refused start
    /// is retried.
    @Test func aSourceThatCannotStartIsRetried() {
        let (listening, _, retry) = listening(canStart: false)

        #expect(!listening.isListening)
        #expect(retry.interval == 1)
    }

    @Test func aGrantThatArrivesLaterIsPickedUpWithoutARelaunch() {
        let (listening, sensor, retry) = listening(canStart: false)

        sensor.canStart = true
        retry.fire()

        #expect(listening.isListening)
        #expect(retry.interval == nil)
    }

    // MARK: - The switch, which is off on purpose rather than failing

    @Test func switchingOffStopsTheSource() {
        let (listening, sensor, _) = listening(canStart: true)

        listening.isOn = false

        #expect(!listening.isListening)
        #expect(sensor.stops == 1)
    }

    /// Left running, the retry would start the sensor again: off has to mean off.
    @Test func switchingOffWhileRetryingStopsTheRetryToo() {
        let (listening, sensor, retry) = listening(canStart: false)

        listening.isOn = false
        sensor.canStart = true
        retry.fire()

        #expect(retry.interval == nil)
        #expect(!listening.isListening)
    }

    /// The menu asks on every opening; on a deliberately-off app that must do nothing, or the menu
    /// is a second on-switch nobody chose.
    @Test func attemptingWhileOffDoesNothing() {
        let (listening, _, retry) = listening(canStart: true)
        listening.isOn = false

        listening.attempt()

        #expect(!listening.isListening)
        #expect(retry.interval == nil)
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
}
