import Clocks
import Foundation
import Recognition
import Testing

/// What the badge, the menu and the banner all report: whether something is wrong with the app, and
/// which of the two things it is. Every state is reached through the two objects, not through flags
/// a test could set to a combination that cannot happen.
@MainActor
@Suite struct InputMonitoringDenialTests {
    private final class IdleClock: Scheduling {
        func schedule(
            in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void
        ) {}
        func cancel() {}
    }

    private func app(isOn: Bool) -> Listening {
        Listening(start: { true }, stop: {}, clock: IdleClock(), isOn: isOn)
    }

    private func allowed(_ answer: Bool) -> InputMonitoring {
        InputMonitoring(isGranted: answer, ask: { nil }, clock: IdleClock(), granted: {})
    }

    private func turnedOff() async -> InputMonitoring {
        let monitoring = InputMonitoring(isGranted: true, ask: { false }, clock: IdleClock(), granted: {})
        await monitoring.askAgain()
        return monitoring
    }

    @Test func allowedIsNotADenial() {
        #expect(allowed(true).denial(whileOn: app(isOn: true)) == nil)
    }

    @Test func neverAllowedIsADenialWhileTheAppIsOn() {
        #expect(allowed(false).denial(whileOn: app(isOn: true)) == .notAllowed)
    }

    /// Its own case, because the app goes on working: this process keeps the permission until it
    /// quits.
    @Test func turnedOffAfterBeingAllowedIsItsOwnDenial() async {
        #expect(await turnedOff().denial(whileOn: app(isOn: true)) == .turnedOff)
    }

    @Test func switchedOffIsNotADenial() async {
        #expect(allowed(false).denial(whileOn: app(isOn: false)) == nil)
        #expect(await turnedOff().denial(whileOn: app(isOn: false)) == nil)
    }

    /// The other gate, which the switch cannot close: the window's banner reports it while the
    /// switch is off.
    @Test func whatIsWrongWithThePermissionOutlivesTheSwitch() async {
        #expect(allowed(false).denial == .notAllowed)
        #expect(await turnedOff().denial == .turnedOff)
    }

    @Test func anAllowedAppHasNothingWrongWithItsPermission() {
        #expect(allowed(true).denial == nil)
    }

    /// A press while switched off creates no tap, so there is no dialog to raise: it has to open
    /// the pane.
    @Test func aSwitchedOffAppIsSentToTheSettingsPane() {
        var opened: URL?
        InputMonitoring.allow(app(isOn: false), openingThePane: { opened = $0 })

        #expect(opened != nil)
    }

    /// Creating the tap is the only moment macOS's own dialog can be raised.
    @Test func anAppWithNoTapYetRaisesTheDialogRatherThanThePane() {
        let listening = app(isOn: true)
        var opened: URL?
        InputMonitoring.allow(listening, openingThePane: { opened = $0 })

        #expect(opened == nil)
        #expect(listening.isListening)
    }

    /// Turned off explains when the app that is still working stops: the one fact its state line
    /// hides.
    @Test func bothDenialsCarryTwoLinesAndNeitherRepeatsTheOther() {
        #expect(InputMonitoring.Denial.notAllowed.words != InputMonitoring.Denial.turnedOff.words)
        #expect(InputMonitoring.Denial.notAllowed.detail != nil)
        #expect(InputMonitoring.Denial.turnedOff.detail != nil)
        #expect(
            InputMonitoring.Denial.notAllowed.detail != InputMonitoring.Denial.turnedOff.detail)
    }
}
