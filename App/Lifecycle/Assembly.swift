import AppKit
import Clocks
import Recognition
import Recordings
import Trackpads

/// Every part of the app, built in the one order that works: the settings store first, since the
/// bound actions read the Multiple taps switch from it. Everything here outlives every window.
@MainActor
final class Assembly {
    let listening: Listening
    let permission: AccessibilityPermission
    let trackpadMonitor: TrackpadMonitor
    let settingsStore: SettingsStore
    let gestureHistory: GestureHistory
    let boundActions: BoundActions
    let systemOptions: SystemOptions

    private let machine: Machine
    private let actionRunner: ActionRunner

    private var onboarding: Onboarding?

    /// Held only to keep it alive: AppKit removes a status item nobody holds.
    private var statusItem: StatusItem?

    var debugTools: DebugTools? { machine.debugTools }

    private var window: Window?

    private(set) lazy var statusMenu = StatusMenu(
        listening: listening, permission: permission, settingsStore: settingsStore,
        debugTools: debugTools,
        showWindow: { [unowned self] in showWindow() })

    init(on machine: Machine) {
        self.machine = machine

        // Before anything that judges by a setting: Debug Logging off must also silence the
        // registry line.
        settingsStore = SettingsStore(defaults: machine.defaults)
        let settingsStore = settingsStore

        let debugTools = machine.debugTools
        let log = debugTools?.log
        log?.isOn = settingsStore.settings.isLogging
        log?.report(Trackpad.all())
        debugTools?.recording?.isOn = settingsStore.settings.isRecording

        gestureHistory = GestureHistory()

        systemOptions = machine.systemOptions
        boundActions = BoundActions(
            defaults: machine.defaults, systemOptions: systemOptions,
            isMultiTapOn: { settingsStore.settings.recognition.isMultiTapOn })
        actionRunner = ActionRunner(
            boundActions: boundActions,
            posting: machine.posting,
            withheld: { log?.report(withheld: $0, by: $1, at: $2) }
        )

        // The monitor is built before this assembly is whole, so its closures reach it through a
        // weak reference and capture locals, never `self`.
        weak var whole: Assembly?
        trackpadMonitor = TrackpadMonitor(
            thresholds: settingsStore.settings.recognition.thresholds,
            clock: machine.deadlineClock,
            watch: { said, time in
                debugTools?.heard(said, at: time) {
                    whole?.trackpadMonitor.strokes.flatMap(\.contacts) ?? []
                }
            }
        ) { event in whole?.heard(event) }

        permission = machine.permission

        let monitor = trackpadMonitor
        listening = Listening(
            start: {
                let started = machine.startTaps(monitor)
                if started, !monitor.watchesDepartures { log?.reportDeparturesUnwatched() }
                return started
            },
            stop: { machine.stopTaps(monitor) },
            clock: machine.retryClock,
            isOn: settingsStore.settings.isOn,
            permission: permission
        )
        whole = self

        // Last, because each watch takes the assembly whole. Claimed counts are told to the monitor
        // before `start()` attempts the tap, and whenever they move.
        onEveryChange(self) { assembly in
            assembly.trackpadMonitor.claims = assembly.boundActions.claims
        }

        route(\.recognition.thresholds) { $0.trackpadMonitor.set(thresholds: $1) }
        route(\.isOn) { $1 ? $0.listening.switchOn() : $0.listening.switchOff() }
        route(\.isLogging) { $0.debugTools?.log.isOn = $1 }
        route(\.isRecording) { $0.debugTools?.recording?.isOn = $1 }
    }

    /// Hands `apply` each value the setting moves to after this call, never the one it starts at.
    private func route<Value: Equatable>(
        _ path: KeyPath<Settings, Value>,
        to apply: @escaping @MainActor (Assembly, Value) -> Void
    ) {
        var handedOn = settingsStore.settings[keyPath: path]
        onEveryChange(self) { assembly in
            let value = assembly.settingsStore.settings[keyPath: path]
            // Every setting is one observed value, so without this every route fires on any move.
            guard value != handedOn else { return }
            handedOn = value
            apply(assembly, value)
        }
    }

    func heard(_ event: GestureEvent) {
        debugTools?.heard(event)
        gestureHistory.heard(event)
        actionRunner.heard(event)
    }

    func owedOnboarding() -> Onboarding? {
        Onboarding(
            permission: permission, isOn: listening.isOn, boundActions: boundActions,
            systemOptions: systemOptions, defaults: machine.defaults,
            bringToFront: machine.bringToFront)
    }

    /// Puts the app in the menu bar and the tap in the run loop, last: the tap must reach the run
    /// loop only once everything its events arrive at has been built.
    func start() {
        statusItem = StatusItem(listening: listening, menu: statusMenu)
        onboarding = owedOnboarding()
        if onboarding != nil {
            showWindow()
        }
        listening.attempt()
        Task { await permission.askAgain() }
    }

    func finish() {
        debugTools?.recording?.finish()
    }

    func showWindow() {
        let window = self.window ?? newWindow()
        self.window = window
        window.show()
        // After `show`, so the sheet arrives with the window, not under one still being built.
        if let onboarding, onboarding.step != nil {
            OnboardingSheet.raise(onboarding, over: window)
        }
    }

    func newWindow() -> Window {
        Window(over: self, whenClosed: { [weak self] in self?.window = nil })
    }
}

extension Assembly {
    @MainActor
    struct Machine {
        let defaults: UserDefaults
        let systemOptions: SystemOptions
        let permission: AccessibilityPermission
        let startTaps: @MainActor (TrackpadMonitor) -> Bool
        let stopTaps: @MainActor (TrackpadMonitor) -> Void
        let retryClock: Scheduling
        let deadlineClock: Scheduling
        let bringToFront: @MainActor () -> Void
        let posting: Posting
        let debugTools: DebugTools?

        static func live() -> Machine {
            #if DEBUG
            CleanLaunch.hideWhatIsStored()
            let recording = Recording.inApplicationSupport()
            let debugTools: DebugTools? = DebugTools(
                log: DebugLog(), recording: recording, summary: DebugSummary(),
                marker: RecordingMarker(marking: recording))
            #else
            let debugTools: DebugTools? = nil
            #endif
            let log = debugTools?.log

            return Machine(
                defaults: .standard,
                systemOptions: SystemOptions(),
                permission: .live(),
                startTaps: { $0.start() },
                stopTaps: { $0.stop() },
                retryClock: RunLoopClock(),
                deadlineClock: RunLoopClock(),
                bringToFront: { NSApp.takeTheForeground() },
                posting: HIDPosting(failed: { log?.report(failed: $0, because: $1) }),
                debugTools: debugTools)
        }
    }
}
