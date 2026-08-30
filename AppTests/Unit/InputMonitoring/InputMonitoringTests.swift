import Clocks
import Foundation
import Testing

@testable import Trackpads

/// The permission, which macOS answers once per process and then repeats for as long as it lives.
/// The launch answer arrives as `isGranted`; every later read goes through `ask`, a child process
/// in the app. A test sets what the child answers and winds the retry by hand.
@MainActor
@Suite struct InputMonitoringTests {
    /// The child, as a value a test can set. `nil` is a child that could not be run.
    private final class Child {
        var answers: Bool?
        private(set) var asks = 0

        init(answers: Bool?) { self.answers = answers }

        func ask() -> Bool? {
            asks += 1
            return answers
        }
    }

    private func monitoring(
        granted: Bool
    ) -> (InputMonitoring, Child, HandWoundClock, grants: Grants) {
        let child = Child(answers: granted)
        let retry = HandWoundClock()
        let grants = Grants()
        let monitoring = InputMonitoring(
            isGranted: granted, ask: { child.ask() }, clock: retry, granted: { grants.note() })
        return (monitoring, child, retry, grants)
    }

    /// A reference box, so a test counts every announcement rather than seeing only the last.
    private final class Grants {
        private(set) var announced = 0
        func note() { announced += 1 }
    }

    // MARK: - Asking

    /// Answers at once and asks nothing: the launch read is the caller's. Starts no timer, and the
    /// first answer is not announced as a change.
    @Test func constructingOneAnswersAtOnceAndAsksNothing() {
        let (monitoring, child, retry, grants) = monitoring(granted: true)

        #expect(monitoring.isGranted)
        #expect(child.asks == 0)
        #expect(retry.seconds == nil)
        #expect(grants.announced == 0)
    }

    // MARK: - Watching, but only while the answer is no

    /// Asked again only while the answer is no: the person who grants it will not come and tell us.
    @Test func aRefusalIsAskedAboutAgainOnAClock() async {
        let (monitoring, _, retry, _) = monitoring(granted: false)

        await monitoring.askAgain()

        #expect(retry.seconds == 3)
    }

    /// Nothing is watched while the permission is held: no change in it alters what that process
    /// does.
    @Test func aHeldPermissionIsNotWatched() async {
        let (monitoring, _, retry, _) = monitoring(granted: true)

        await monitoring.askAgain()

        #expect(retry.seconds == nil)
    }

    @Test func aGrantThatArrivesIsHeldAndAnnounced() async {
        let (monitoring, child, retry, grants) = monitoring(granted: false)
        await monitoring.askAgain()

        child.answers = true
        await retry.fire()

        #expect(monitoring.isGranted)
        #expect(monitoring.isHeld)
        #expect(grants.announced == 1)
    }

    @Test func askingStopsOnceTheAnswerIsYes() async {
        let (monitoring, child, retry, _) = monitoring(granted: false)
        await monitoring.askAgain()

        child.answers = true
        await retry.fire()

        #expect(retry.seconds == nil)
    }

    /// A failure to ask is not an answer: the last one stands and the clock is left as it was.
    @Test func aChildThatCouldNotBeRunLeavesTheAnswerAndTheClockAsTheyWere() async {
        let (monitoring, child, retry, grants) = monitoring(granted: false)
        await monitoring.askAgain()

        child.answers = nil
        await retry.fire()

        #expect(!monitoring.isGranted)
        #expect(retry.seconds == 3)
        #expect(grants.announced == 0)
    }

    // MARK: - The grant, and only the grant

    /// The grant is announced once: asking again on every activation would rebuild the tap and drop
    /// contacts for nothing.
    @Test func aPermissionAlreadyHeldIsNotAnnouncedAgain() async {
        let (monitoring, _, _, grants) = monitoring(granted: true)

        await monitoring.askAgain()
        await monitoring.askAgain()

        #expect(grants.announced == 0)
    }

    /// The process keeps the permission until it quits, so turning it off leaves nothing to act on.
    @Test func turningItOffChangesTheAnswerAndAnnouncesNothing() async {
        let (monitoring, child, _, grants) = monitoring(granted: true)

        child.answers = false
        await monitoring.askAgain()

        #expect(!monitoring.isGranted)
        #expect(monitoring.isHeld)
        #expect(grants.announced == 0)
    }

    @Test func turningItOffStartsNoClock() async {
        let (monitoring, child, retry, _) = monitoring(granted: true)

        child.answers = false
        await monitoring.askAgain()

        #expect(retry.seconds == nil)
    }
}
