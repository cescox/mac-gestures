import AppKit
import Testing

/// The window is a stand-in that records what it was told; no app is launched.
@MainActor
@Suite struct StatusMenuHeaderTests {
    /// The switch draws in the accent colour only while its window is key, and a menu's window
    /// never is. Nothing else would notice that line going missing.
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
