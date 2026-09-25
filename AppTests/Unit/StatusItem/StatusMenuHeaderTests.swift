import AppKit
import Testing

/// The line under the app's name in the status menu, and what the row does to its window.
@MainActor
@Suite struct StatusMenuHeaderTests {
    @Test func switchedOffSaysSo() {
        #expect(StatusMenuHeader.words(for: .switchedOff) == "Off")
    }

    @Test func watchingSaysWhatTheAppIsDoing() {
        #expect(StatusMenuHeader.words(for: .watching)
            == "Watching your trackpad")
    }

    /// The app creates no tap without the permission, so a tap line would report a start never
    /// made.
    @Test func aMissingPermissionNamesThePermissionRatherThanTheTap() {
        #expect(StatusMenuHeader.words(for: .permissionMissing)
            == "Not seeing your trackpad")
    }

    @Test func notStartedSaysTheTapDidNotStart() {
        #expect(StatusMenuHeader.words(for: .notStarted) == "Not started")
    }

    // MARK: - What the row does to its window

    /// A menu's window is never key, so the switch would draw grey; the row tells it otherwise.
    @Test func theRowTellsTheWindowItLandsInThatItIsKey() {
        let app = AppParts()
        defer { app.remove() }
        let header = StatusMenuHeader(listening: app.listening, settingsStore: app.settingsStore)
        let window = RecordingWindow(
            contentRect: .zero, styleMask: [], backing: .buffered, defer: true)

        header.viewWillMove(toWindow: window)

        #expect(window.wasToldItIsKey)
    }
}

/// A window that records being told it became key, which a menu's window never does. Not passed to
/// `super`: only the fact that it was told matters.
@MainActor
private final class RecordingWindow: NSWindow {
    var wasToldItIsKey = false

    override func becomeKey() { wasToldItIsKey = true }
}
