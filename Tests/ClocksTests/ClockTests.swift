import Foundation
import Testing
@testable import Clocks

/// The run loop's timer, driven on a real run loop: a fake `Timer` would test the thing replaced,
/// and one timer at a time and a cancel that takes it off the run loop are invisible by looking.
@Suite(.serialized) @MainActor struct ClockTests {
    // MARK: - The waking, which happens once

    @Test func aWakingHappensAfterTheDelayItWasGiven() async {
        let clock = Clock()
        var rings = 0

        clock.schedule(in: 0.02, repeats: false) { rings += 1 }
        spin(for: 0.1)

        #expect(rings == 1)
    }

    /// Replaced, never added to: the deadline moves on almost every event.
    @Test func windingItAgainReplacesTheWakingPending() async {
        let clock = Clock()
        var rings = 0

        clock.schedule(in: 0.02, repeats: false) { rings += 1 }
        clock.schedule(in: 0.04, repeats: false) { rings += 1 }
        spin(for: 0.12)

        #expect(rings == 1)
    }

    @Test func aCancelledWakingNeverHappens() async {
        let clock = Clock()
        var rings = 0

        clock.schedule(in: 0.02, repeats: false) { rings += 1 }
        clock.cancel()
        spin(for: 0.1)

        #expect(rings == 0)
    }

    /// A cancel leaves the alarm usable: a new tap winds it again.
    @Test func aWakingCancelledAndWoundAgainStillHappens() async {
        let clock = Clock()
        var rings = 0

        clock.schedule(in: 0.02, repeats: false) { rings += 1 }
        clock.cancel()
        clock.schedule(in: 0.02, repeats: false) { rings += 1 }
        spin(for: 0.1)

        #expect(rings == 1)
    }

    // MARK: - The retrying, which comes back

    /// Unlike the waking, this one comes back: a grant that arrives after launch is picked up.
    @Test func aRetryKeepsAskingUntilItIsCancelled() async {
        let clock = Clock()
        var attempts = 0

        clock.schedule(in: 0.02, repeats: true) { attempts += 1 }
        spin(for: 0.13)
        clock.cancel()

        #expect(attempts >= 2, "the retry fired \(attempts) times, which is not repeating")
    }

    @Test func aCancelledRetryStopsAsking() async {
        let clock = Clock()
        var attempts = 0

        clock.schedule(in: 0.02, repeats: true) { attempts += 1 }
        spin(for: 0.05)
        clock.cancel()
        let atCancel = attempts
        spin(for: 0.1)

        #expect(attempts == atCancel, "it fired \(attempts - atCancel) more times after cancelling")
    }

    /// The run loop keeps a scheduled timer alive, so one never invalidated would fire into a freed
    /// closure. What shows from here is that it stops.
    @Test func aRetryThatGoesOutOfScopeStopsFiring() async {
        var attempts = 0
        do {
            let clock = Clock()
            clock.schedule(in: 0.02, repeats: true) { attempts += 1 }
            spin(for: 0.05)
        }
        let atRelease = attempts
        spin(for: 0.1)

        #expect(attempts == atRelease, "it fired \(attempts - atRelease) times after being released")
    }

    /// Runs the main run loop for `seconds`; `swift test` spins none of its own.
    ///
    /// Looped, never one `run(until:)`: that returns the instant nothing is scheduled, which would
    /// let "and then it stopped" pass without waiting.
    private func spin(for seconds: TimeInterval) {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            RunLoop.main.run(until: min(deadline, Date().addingTimeInterval(0.005)))
        }
    }
}
