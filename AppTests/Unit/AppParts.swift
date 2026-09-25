import Clocks
import Foundation
import Recognition
import Recordings
import Trackpads

/// The app's objects wired as `Assembly` wires them, over domains of the test's own; `remove()`
/// when the test ends. Nothing reaches past the test: answers are values, requests are counted.
@MainActor final class AppParts {
    let domains = Domains()
    let permission: AccessibilityPermission
    let listening: Listening
    let settingsStore: SettingsStore
    let systemGestures: SystemGestures
    let boundActions: BoundActions
    let monitor = TrackpadMonitor(thresholds: Thresholds(), clock: Clock(), report: { _ in })
    let reported = Reported()

    /// What the permission's next ask answers. Nil is an ask that could not be made.
    var nextAnswer: Bool? {
        get { answers.next }
        set { answers.next = newValue }
    }

    var requests: Int { requestCount.value }

    private(set) var broughtToFront = 0

    /// Boxes, because the permission's closures are made before `self` is whole.
    private let answers = Answers()
    private let requestCount = RequestCount()
    private final class Answers { var next: Bool? }
    private final class RequestCount { var value = 0 }

    /// Launched trusted or not, with the switch loaded as `isOn`. The next ask answers what it
    /// launched with until a test says otherwise.
    init(trusted: Bool = true, isOn: Bool = true) {
        let answers = answers
        answers.next = trusted
        let requestCount = requestCount
        permission = AccessibilityPermission(
            isTrusted: trusted, ask: { answers.next }, openThePane: {},
            requestAccess: { requestCount.value += 1 }, clock: HandWoundClock())
        listening = Listening(
            start: { true }, stop: {}, clock: HandWoundClock(), isOn: isOn, permission: permission)
        settingsStore = SettingsStore(on: domains.app.defaults)
        systemGestures = domains.gestures()
        boundActions = BoundActions(
            defaults: domains.app.defaults, systemGestures: systemGestures,
            isMultiTapOn: settingsStore.settings.thresholds.isMultiTapOn)
    }

    func window() -> Window {
        Window(
            listening: listening, permission: permission, trackpadMonitor: monitor,
            reported: reported, settingsStore: settingsStore, boundActions: boundActions,
            systemGestures: systemGestures, recording: nil, whenClosed: {})
    }

    func onboarding() -> Onboarding? {
        Onboarding(
            permission: permission, isOn: listening.isOn, boundActions: boundActions,
            systemGestures: systemGestures, defaults: domains.app.defaults,
            bringToFront: { [unowned self] in broughtToFront += 1 })
    }

    func statusMenu(
        recording: Recording.Writer? = nil, summary: StatusMenuDebug? = nil
    ) -> StatusMenu {
        StatusMenu(
            listening: listening, permission: permission, settingsStore: settingsStore,
            recording: recording, summary: summary, showSettings: {})
    }

    func remove() { domains.remove() }
}
