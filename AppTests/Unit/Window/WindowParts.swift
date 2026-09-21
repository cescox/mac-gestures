import Clocks
import Foundation
import Recognition
import Trackpads

@MainActor final class WindowParts {
    let listening = Listening(start: { true }, stop: {}, clock: Clock(), isOn: false)
    let permission = AccessibilityPermission(isTrusted: true, ask: { true }, clock: Clock())
    let monitor = TrackpadMonitor(thresholds: Thresholds(), clock: Clock(), report: { _ in })
    let reported = Reported()
    let settingsStore = SettingsStore(
        defaults: DefaultsSuite.fresh("window").defaults,
        loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
        pushLogging: { _ in }, pushRecording: { _ in })
    let boundActions: BoundActions
    let systemGestures: SystemGestures

    init() {
        let domains = Domains()
        systemGestures = domains.gestures()
        // One watcher for the store and the pages, as the app wires it.
        boundActions = BoundActions(defaults: domains.app.defaults, systemGestures: systemGestures)
    }

    func window() -> Window {
        Window(
            listening: listening, permission: permission, trackpadMonitor: monitor,
            reported: reported, settingsStore: settingsStore, boundActions: boundActions,
            systemGestures: systemGestures, recording: nil, isPermissionSheetOwed: { false },
            whenPermissionSheetShown: {}, whenClosed: {})
    }
}
