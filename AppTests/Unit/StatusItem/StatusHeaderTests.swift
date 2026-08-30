import AppKit
import Clocks
import Testing

/// The line under the app's name in the status menu, and what the row does to its window.
@MainActor
@Suite struct StatusHeaderTests {
    @Test func switchedOffSaysSoAndSaysNothingAboutThePermission() {
        let listening = listening(canStart: true, isOn: false)

        #expect(StatusHeader.words(listening: listening, inputMonitoring: allowed()) == "Off")
    }

    @Test func onAndListeningSaysWhatTheAppIsDoing() {
        let listening = listening(canStart: true, isOn: true)

        #expect(StatusHeader.words(listening: listening, inputMonitoring: allowed())
            == "Watching for taps")
    }

    /// Answered before the tap: a first launch under this denial has created no tap at all, so
    /// asking about the tap first would report a start that was never attempted.
    @Test func neverAllowedNamesThePermissionRatherThanTheTap() {
        let listening = listening(canStart: false, isOn: true)

        #expect(StatusHeader.words(listening: listening, inputMonitoring: neverAllowed())
            == "Not seeing your taps")
    }

    @Test func allowedButUnstartedSaysTheTapDidNotStart() {
        let listening = listening(canStart: false, isOn: true)

        #expect(StatusHeader.words(listening: listening, inputMonitoring: allowed())
            == "Not started")
    }

    /// The process keeps the permission until it quits, so saying it had stopped would be a lie.
    @Test func aPermissionTurnedOffAfterAGrantStillReadsAsWatching() async {
        let listening = listening(canStart: true, isOn: true)
        let inputMonitoring = allowed(butNowSays: false)
        await inputMonitoring.askAgain()

        #expect(inputMonitoring.isHeld)
        #expect(StatusHeader.words(listening: listening, inputMonitoring: inputMonitoring)
            == "Watching for taps")
    }

    // MARK: - What the row does to its window

    /// A menu's window is never key, so the switch would draw grey; the row tells it otherwise.
    @Test func theRowTellsTheWindowItLandsInThatItIsKey() {
        let header = StatusHeader(
            listening: listening(canStart: true, isOn: true),
            inputMonitoring: allowed(),
            whenToggled: { _ in }
        )
        let window = RecordingWindow(
            contentRect: .zero, styleMask: [], backing: .buffered, defer: true)

        header.viewWillMove(toWindow: window)

        #expect(window.wasToldItIsKey)
    }

    // MARK: - The two under test

    /// Attempted, as the app attempts it: `isListening` is false until something tries.
    private func listening(canStart: Bool, isOn: Bool) -> Listening {
        let listening = Listening(
            start: { canStart }, stop: {}, clock: HandWoundClock(), isOn: isOn)
        listening.attempt()
        return listening
    }

    /// `butNowSays` is what the next ask answers: the only way to reach held-but-revoked.
    private func allowed(butNowSays answer: Bool = true) -> InputMonitoring {
        InputMonitoring(isGranted: true, ask: { answer }, clock: HandWoundClock(), granted: {})
    }

    private func neverAllowed() -> InputMonitoring {
        InputMonitoring(isGranted: false, ask: { false }, clock: HandWoundClock(), granted: {})
    }
}

/// Records being told it became key, which a real menu's window never does on its own.
/// Not passed to `super`: nothing here wants a real key window.
@MainActor
private final class RecordingWindow: NSWindow {
    var wasToldItIsKey = false

    override func becomeKey() { wasToldItIsKey = true }
}
