import AppKit
import Clocks
import Testing

/// The line under the app's name in the status menu, and what the row does to its window.
@MainActor
@Suite struct StatusMenuHeaderTests {
    @Test func switchedOffSaysSoAndSaysNothingAboutThePermission() {
        let listening = listening(canStart: true, isOn: false)

        #expect(StatusMenuHeader.words(listening: listening, permission: allowed()) == "Off")
    }

    @Test func onAndListeningSaysWhatTheAppIsDoing() {
        let listening = listening(canStart: true, isOn: true)

        #expect(StatusMenuHeader.words(listening: listening, permission: allowed())
            == "Watching your trackpad")
    }

    /// Answered before the tap: a denied launch creates no tap, so asking about it first would
    /// report a start that was never attempted.
    @Test func aDenialNamesThePermissionRatherThanTheTap() {
        let listening = listening(canStart: false, isOn: true)

        #expect(StatusMenuHeader.words(listening: listening, permission: denied())
            == "Not seeing your trackpad")
    }

    @Test func allowedButUnstartedSaysTheTapDidNotStart() {
        let listening = listening(canStart: false, isOn: true)

        #expect(StatusMenuHeader.words(listening: listening, permission: allowed())
            == "Not started")
    }

    // MARK: - What the row does to its window

    /// A menu's window is never key, so the switch would draw grey; the row tells it otherwise.
    @Test func theRowTellsTheWindowItLandsInThatItIsKey() {
        let header = StatusMenuHeader(
            listening: listening(canStart: true, isOn: true),
            permission: allowed(),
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

    private func allowed() -> AccessibilityPermission {
        AccessibilityPermission(isTrusted: true, ask: { true }, clock: HandWoundClock())
    }

    private func denied() -> AccessibilityPermission {
        AccessibilityPermission(isTrusted: false, ask: { false }, clock: HandWoundClock())
    }
}

/// A window that records being told it became key, which a menu's window never does. Not passed to
/// `super`: only the fact that it was told matters.
@MainActor
private final class RecordingWindow: NSWindow {
    var wasToldItIsKey = false

    override func becomeKey() { wasToldItIsKey = true }
}
