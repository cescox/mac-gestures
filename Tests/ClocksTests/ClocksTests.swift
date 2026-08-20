import Foundation
import Testing
@testable import Clocks

/// The two live clocks, driven on a real run loop: a fake `Timer` would test what was replaced.
/// Serialized, and mandatory: these tests spin the main run loop, so run together one test's timer
/// would fire inside another's wait.
@Suite(.serialized) @MainActor struct ClocksTests {
    // MARK: - The alarm, which goes off once

    @Test func anAlarmGoesOffAfterTheDelayItWasGiven() {
        let alarm = TimerAlarm()
        var rings = 0

        alarm.ring(in: 0.02) { rings += 1 }
        spin(for: 0.1)

        #expect(rings == 1)
    }

    /// Replaced, never added to: the deadline moves on almost every frame, so a second timer would
    /// fire at every deadline ever given.
    @Test func settingTheAlarmAgainReplacesTheOnePending() {
        let alarm = TimerAlarm()
        var rings = 0

        alarm.ring(in: 0.02) { rings += 1 }
        alarm.ring(in: 0.04) { rings += 1 }
        spin(for: 0.12)

        #expect(rings == 1)
    }

    @Test func aCancelledAlarmNeverGoesOff() {
        let alarm = TimerAlarm()
        var rings = 0

        alarm.ring(in: 0.02) { rings += 1 }
        alarm.cancel()
        spin(for: 0.1)

        #expect(rings == 0)
    }

    /// A cancel leaves the alarm usable: a new tap winds it again.
    @Test func anAlarmCancelledAndSetAgainStillGoesOff() {
        let alarm = TimerAlarm()
        var rings = 0

        alarm.ring(in: 0.02) { rings += 1 }
        alarm.cancel()
        alarm.ring(in: 0.02) { rings += 1 }
        spin(for: 0.1)

        #expect(rings == 1)
    }

    // MARK: - The retry, which keeps asking

    @Test func aRetryKeepsAskingUntilItIsCancelled() {
        let retry = TimerRetry()
        var attempts = 0

        retry.every(0.02) { attempts += 1 }
        spin(for: 0.13)
        retry.cancel()

        #expect(attempts >= 2, "the retry fired \(attempts) times, which is not repeating")
    }

    @Test func aCancelledRetryStopsAsking() {
        let retry = TimerRetry()
        var attempts = 0

        retry.every(0.02) { attempts += 1 }
        spin(for: 0.05)
        retry.cancel()
        let atCancel = attempts
        spin(for: 0.1)

        #expect(attempts == atCancel, "it fired \(attempts - atCancel) more times after cancelling")
    }

    /// The run loop holds a scheduled timer whether or not anything holds the clock, so one that
    /// goes out of scope without invalidating would fire into a freed closure.
    @Test func aClockThatGoesOutOfScopeStopsFiring() {
        var attempts = 0
        do {
            let retry = TimerRetry()
            retry.every(0.02) { attempts += 1 }
            spin(for: 0.05)
        }
        let atRelease = attempts
        spin(for: 0.1)

        #expect(attempts == atRelease, "it fired \(attempts - atRelease) times after being released")
    }

    /// Runs the main run loop until `seconds` have passed; `swift test` spins none of its own.
    /// Looped rather than one `run(until:)`, which returns the instant nothing is scheduled: after
    /// a cancel it waits no time, and "and then it stopped" passes without watching.
    private func spin(for seconds: TimeInterval) {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            RunLoop.main.run(until: min(deadline, Date().addingTimeInterval(0.005)))
        }
    }
}
