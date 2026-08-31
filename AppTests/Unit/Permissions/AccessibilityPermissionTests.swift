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

    /// A reference box, so a test counts every announcement rather than seeing only the last.
    private final class Grants {
        private(set) var announced = 0
        func note() { announced += 1 }
    }

    private func permission(
        trusted: Bool
    ) -> (
        permission: AccessibilityPermission, answers: Answers, clock: HandWoundClock, grants: Grants
    ) {
        let answers = Answers(trusted)
        let clock = HandWoundClock()
        let grants = Grants()
        let permission = AccessibilityPermission(
            isTrusted: trusted, ask: { answers.ask() }, clock: clock)
        permission.whenGranted = { grants.note() }
        return (permission, answers, clock, grants)
    }

    private func app(isOn: Bool) -> Listening {
        Listening(start: { true }, stop: {}, clock: HandWoundClock(), isOn: isOn)
    }

    // MARK: - Asking

    /// Answers straight away without asking: the launch read is the caller's to take. Watches
    /// nothing yet, so no timer reaches the run loop and no process is spawned.
    @Test func constructingOneAnswersAtOnceAndAsksNothing() {
        let (permission, answers, clock, grants) = permission(trusted: true)

        #expect(permission.isTrusted)
        #expect(answers.asks == 0)
        #expect(clock.seconds == nil)
        #expect(grants.announced == 0)
    }

    /// Nobody comes back to say they granted it; they move a switch in System Settings.
    @Test func aRefusalIsAskedAboutAgainOnAClock() async {
        let (permission, _, clock, _) = permission(trusted: false)

        await permission.askAgain()

        #expect(clock.seconds == 3)
    }

    /// A revoke is drawn by the places that report it rather than acted on.
    @Test func aHeldPermissionIsNotWatched() async {
        let (permission, _, clock, _) = permission(trusted: true)

        await permission.askAgain()

        #expect(clock.seconds == nil)
    }

    /// A tap created before the grant sees only the app's own window, so the arrival must reach
    /// whoever builds a new one.
    @Test func aGrantThatArrivesIsAnnounced() async {
        let (permission, answers, clock, grants) = permission(trusted: false)
        await permission.askAgain()

        answers.next = true
        await clock.fire()

        #expect(permission.isTrusted)
        #expect(grants.announced == 1)
    }

    @Test func askingStopsOnceTheAnswerIsYes() async {
        let (permission, answers, clock, _) = permission(trusted: false)
        await permission.askAgain()

        answers.next = true
        await clock.fire()

        #expect(clock.seconds == nil)
    }

    /// Announced on the movement, never the read: this runs on every activation and menu opening.
    @Test func anAnswerThatHasNotMovedAnnouncesNothing() async {
        let (permission, _, _, grants) = permission(trusted: true)

        await permission.askAgain()
        await permission.askAgain()

        #expect(grants.announced == 0)
    }

    /// Granted, revoked and granted again announces twice: the second grant needs a second tap.
    @Test func aGrantAfterARevokeIsAnnouncedAgain() async {
        let (permission, answers, _, grants) = permission(trusted: false)

        answers.next = true
        await permission.askAgain()
        answers.next = false
        await permission.askAgain()
        answers.next = true
        await permission.askAgain()

        #expect(grants.announced == 2)
    }

    /// A process that could not be run is not an answer: acting on it would change the app's belief
    /// on a failure to ask rather than on macOS.
    @Test func anAskThatCouldNotBeMadeLeavesTheAnswerAndTheClockAsTheyWere() async {
        let (permission, answers, clock, grants) = permission(trusted: false)
        await permission.askAgain()

        answers.next = nil
        await clock.fire()

        #expect(!permission.isTrusted)
        #expect(clock.seconds == 3)
        #expect(grants.announced == 0)
    }

    // MARK: - What is wrong, and whether it is stopping anything

    @Test func anUntrustedAppThatIsSwitchedOnIsDenied() {
        #expect(permission(trusted: false).permission.isDenied(whileOn: app(isOn: true)))
    }

    @Test func aTrustedAppIsNotDenied() {
        #expect(!permission(trusted: true).permission.isDenied(whileOn: app(isOn: true)))
    }

    @Test func anAppSwitchedOffIsNotDenied() {
        #expect(!permission(trusted: false).permission.isDenied(whileOn: app(isOn: false)))
    }

    // MARK: - The remedy

    /// Only the request can put the app in the Accessibility list, and only the pane is certain to
    /// appear, so a press does both.
    @Test func pressingTheRemedyAsksMacOSAndOpensThePane() {
        var asked = false
        var opened: URL?

        AccessibilityPermission.allow(asking: { asked = true }, openingThePane: { opened = $0 })

        #expect(asked)
        #expect(opened != nil)
    }
}
