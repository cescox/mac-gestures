import AppKit
import Clocks
import Foundation
import Recognition
import Recordings
import Testing
import Trackpads

/// What closing the settings window leaves behind. The app is a login item, so a window that
/// stayed alive would draw its pad at the display's refresh rate, unseen, for weeks. Closing
/// cannot be asked here; what is checked is the state a close leaves: a window nobody holds.
@MainActor @Suite struct ClosedWindowTests {
    @Test func aWindowNobodyHoldsIsFreed() {
        let parts = Parts()

        #expect(isFreed { parts.window() })
    }

    @MainActor final class Parts {
        let listening = Listening(start: { true }, stop: {}, clock: Clock(), isOn: false)
        let permission = AccessibilityPermission(isTrusted: true, ask: { true }, clock: Clock())
        let monitor = TrackpadMonitor(thresholds: Thresholds(), clock: Clock(), report: { _ in })
        let reported = Reported()
        let settingsStore = SettingsStore(
            defaults: DefaultsSuite.fresh("window").defaults,
            loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })
        let boundActions = BoundActions(defaults: DefaultsSuite.fresh("window-actions").defaults)

        func window() -> Window {
            Window(
                listening: listening, permission: permission, trackpadMonitor: monitor,
                reported: reported, settingsStore: settingsStore, boundActions: boundActions,
                recording: nil, isPermissionSheetOwed: { false },
                whenPermissionSheetShown: {}, whenClosed: {})
        }
    }
}
