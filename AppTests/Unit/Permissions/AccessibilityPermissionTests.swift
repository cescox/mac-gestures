import Clocks
import Foundation
import Testing

/// The one permission the app asks for, which a process reads honestly once and never again.
/// Nothing here reads the real system: every ask goes through a seam a test controls.
@MainActor
@Suite struct AccessibilityPermissionTests {
    /// The fresh process, as a value a test can set; `nil` is one that could not be run.
    private final class Answers {
        var next: Bool?
        private(set) var asks = 0

        init(_ next: Bool?) { self.next = next }

        func ask() -> Bool? {
            asks += 1
            return next
        }
    }

    private func permission(
        trusted: Bool
    ) -> (permission: AccessibilityPermission, answers: Answers, clock: HandWoundClock) {
        let answers = Answers(trusted)
        let clock = HandWoundClock()
        let permission = AccessibilityPermission(
            isTrusted: trusted, ask: { answers.ask() }, openThePane: {}, requestAccess: {},
            clock: clock)
        return (permission, answers, clock)
    }

    // MARK: - Asking

    /// Answers straight away without asking: the launch read is the caller's to take. Watches
    /// nothing yet, so no timer reaches the run loop and no process is spawned.
    @Test func constructingOneAnswersAtOnceAndAsksNothing() {
        let (permission, answers, clock) = permission(trusted: true)

        #expect(permission.isTrusted)
        #expect(answers.asks == 0)
        #expect(clock.seconds == nil)
    }

    /// Nobody comes back to say they granted it; they move a switch in System Settings.
    @Test func aRefusalIsAskedAboutAgainOnAClock() async {
        let (permission, _, clock) = permission(trusted: false)

        await permission.askAgain()

        #expect(clock.seconds == 3)
    }

    /// A revoke is drawn by the places that report it rather than acted on.
    @Test func aHeldPermissionIsNotWatched() async {
        let (permission, _, clock) = permission(trusted: true)

        await permission.askAgain()

        #expect(clock.seconds == nil)
    }

    /// A tap created before the grant sees only the app's own window, so the arrival must reach
    /// whoever watches for it.
    @Test func aGrantThatArrivesIsHeard() async {
        let (permission, answers, clock) = permission(trusted: false)
        await permission.askAgain()

        answers.next = true
        await clock.fire()

        #expect(permission.isTrusted)
    }

    @Test func askingStopsOnceTheAnswerIsYes() async {
        let (permission, answers, clock) = permission(trusted: false)
        await permission.askAgain()

        answers.next = true
        await clock.fire()

        #expect(clock.seconds == nil)
    }

    /// A process that could not be run is not an answer: acting on it would change the app's belief
    /// on a failure to ask rather than on macOS.
    @Test func anAskThatCouldNotBeMadeLeavesTheAnswerAndTheClockAsTheyWere() async {
        let (permission, answers, clock) = permission(trusted: false)
        await permission.askAgain()

        answers.next = nil
        await clock.fire()

        #expect(!permission.isTrusted)
        #expect(clock.seconds == 3)
    }

    // MARK: - The remedy

    /// Only the request can put the app in the Accessibility list, and only the pane is certain to
    /// appear, so a press does both. The pane comes first so macOS's dialog lands on top of it.
    @Test func pressingTheRemedyOpensThePaneAndThenAsksMacOS() async {
        let happened = Happened()
        let permission = AccessibilityPermission(
            isTrusted: false, ask: { false },
            openThePane: { happened.steps.append("opened") },
            requestAccess: { happened.steps.append("asked") },
            clock: HandWoundClock())

        permission.request()

        #expect(await eventually { happened.steps == ["opened", "asked"] })
    }

    /// A dialog drawn before System Settings has its window up lands behind it.
    @Test func theAskWaitsUntilThePaneIsOnScreen() async throws {
        let happened = Happened()
        let onScreen = Gate()
        let permission = AccessibilityPermission(
            isTrusted: false, ask: { false },
            openThePane: {
                happened.steps.append("opened")
                await onScreen.wait()
            },
            requestAccess: { happened.steps.append("asked") },
            clock: HandWoundClock())

        permission.request()
        try await Task.sleep(for: .milliseconds(50))
        #expect(happened.steps == ["opened"], "macOS was asked before the pane was on screen")

        onScreen.open()
        #expect(await eventually { happened.steps == ["opened", "asked"] })
    }

    /// What the remedy did, in order. A reference box, because the permission holds the closures.
    private final class Happened {
        var steps: [String] = []
    }

    /// A pane that is not on screen until the test says it is.
    @MainActor private final class Gate {
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private var isOpen = false

        func wait() async {
            guard !isOpen else { return }
            await withCheckedContinuation { waiting.append($0) }
        }

        func open() {
            isOpen = true
            waiting.forEach { $0.resume() }
            waiting.removeAll()
        }
    }
}
