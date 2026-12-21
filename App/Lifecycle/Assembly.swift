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
    let permission: Permission
    let trackpadMonitor: TrackpadMonitor
    let settingsStore: SettingsStore
    let gestureHistory: GestureHistory
    let boundActions: BoundActions
    let systemOptions: SystemOptions
    let scrollZoom: ScrollZoom
    let updates: Updates

    private let machine: Machine
    private let actionRunner: ActionRunner

    /// Held only to keep it alive: AppKit removes a status item nobody holds.
    private var statusItem: StatusItem?
    /// Held only to keep it alive: it shows itself on every ask.
    private var permissionPanel: PermissionPanel?

    var debugTools: DebugTools? { machine.debugTools }

    private var window: Window?
    private var onboardingWindow: OnboardingWindow?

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
        scrollZoom = machine.scrollZoom
        boundActions = BoundActions(
            defaults: machine.defaults, systemOptions: systemOptions,
            isMultiTapOn: { settingsStore.settings.recognition.isMultiTapOn })
        actionRunner = ActionRunner(
            boundActions: boundActions,
            posting: machine.posting,
            trackingSpeed: machine.trackingSpeed,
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
        updates = Updates(
            updater: machine.updater, clock: machine.installClock, secondsIdle: machine.secondsIdle,
            isInUse: { whole?.hasWindowOpen ?? true })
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
        guard Self.passes(event, whileOnboardingIsInFront: isOnboardingInFront) else { return }
        actionRunner.heard(event)
    }

    /// Held while onboarding is in front: a gesture tried there would act on its own window, where
    /// Return presses its default button and Lock Screen locks the Mac mid-setup. An end always
    /// passes, or a button held as onboarding came forward would stay down.
    static func passes(_ event: GestureEvent, whileOnboardingIsInFront isInFront: Bool) -> Bool {
        if case .ended = event { true } else { !isInFront }
    }

    /// Whether a window of the app is open, the permission's panel included, which an update waits
    /// to be closed.
    private var hasWindowOpen: Bool {
        window != nil || onboardingWindow != nil || permissionPanel?.window?.isVisible == true
    }

    /// Onboarding's window, or the gesture's sheet over it, has the keyboard.
    private var isOnboardingInFront: Bool {
        guard let window = onboardingWindow?.window, let key = NSApp.keyWindow else { return false }
        return key === window || key.sheetParent === window
    }

    func owedOnboarding() -> Onboarding? {
        Onboarding(
            permission: permission, isOn: listening.isOn, boundActions: boundActions,
            systemOptions: systemOptions, updates: updates, defaults: machine.defaults,
            bringToFront: machine.bringToFront)
    }

    /// Puts the app in the menu bar and the tap in the run loop, last: the tap must reach the run
    /// loop only once everything its events arrive at has been built.
    func start() {
        statusItem = StatusItem(listening: listening, menu: statusMenu)
        if permission.route == .addAndOverride {
            permissionPanel = PermissionPanel(permission: permission)
        }
        if let onboarding = owedOnboarding() {
            showOnboarding(onboarding)
        }
        listening.attempt()
        Task { await permission.readAgain() }
    }

    func finish() {
        debugTools?.recording?.finish()
    }

    /// What Settings… and opening the app again do. While onboarding is up it comes forward
    /// instead: it is what the app needs finished first.
    func showWindow() {
        if let onboardingWindow { return onboardingWindow.show() }
        openWindow()
    }

    private func openWindow(on page: Page? = nil) {
        let window = self.window ?? newWindow()
        self.window = window
        if let page { window.show(page) } else { window.show() }
    }

    private func showOnboarding(_ onboarding: Onboarding) {
        let shown = OnboardingWindow(
            onboarding, over: self,
            chooseActions: { [weak self] fingers in self?.openWindow(on: .gesture(fingers: fingers)) },
            whenClosed: { [weak self] in
                self?.onboardingWindow = nil
                // Finished with Done rather than closed early or by Choose Actions, whose window is
                // already open: point at where the app lives from now on. With the button hidden,
                // by the notch or a menu bar manager, the window instead.
                guard onboarding.isOwed, onboarding.step == nil, let self, self.window == nil
                else { return }
                if self.statusItem?.pointOut() != true { self.openWindow() }
            })
        onboardingWindow = shown
        shown.show()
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
        let scrollZoom: ScrollZoom
        let permission: Permission
        let startTaps: @MainActor (TrackpadMonitor) -> Bool
        let stopTaps: @MainActor (TrackpadMonitor) -> Void
        let retryClock: Scheduling
        let deadlineClock: Scheduling
        let bringToFront: @MainActor () -> Void
        let posting: Posting
        /// The Trackpad pane's Tracking speed, read as each drag begins.
        let trackingSpeed: @MainActor () -> Double
        let updater: any Updater
        let installClock: Scheduling
        /// Seconds since the person last used any input, the trackpad included.
        let secondsIdle: @MainActor () -> TimeInterval
        let debugTools: DebugTools?

        static func live() -> Machine {
            #if DEBUG
            CleanLaunch.hideWhatIsStored()
            let recording = Recording.inApplicationSupport()
            let debugTools: DebugTools? = DebugTools(
                log: DebugLog(), recording: recording, summary: DebugSummary(),
                marker: RecordingMarker(marking: recording))
            // A debug build left installed would be replaced by the release.
            let updater = SparkleUpdater(starts: false)
            #else
            let debugTools: DebugTools? = nil
            let updater = SparkleUpdater(starts: true)
            #endif
            let log = debugTools?.log

            return Machine(
                defaults: .standard,
                systemOptions: SystemOptions(),
                scrollZoom: ScrollZoom(),
                permission: .live(),
                startTaps: { $0.start() },
                stopTaps: { $0.stop() },
                retryClock: RunLoopClock(),
                deadlineClock: RunLoopClock(),
                bringToFront: { NSApp.takeTheForeground() },
                posting: HIDPosting(failed: { log?.report(failed: $0, because: $1) }),
                // Unwritten until the slider is first moved; the stand-in is unmeasured.
                trackingSpeed: {
                    UserDefaults.standard.object(forKey: "com.apple.trackpad.scaling") as? Double ?? 1
                },
                updater: updater,
                installClock: RunLoopClock(),
                // Any input: `kCGAnyInputEventType`, which Swift does not import by name.
                secondsIdle: {
                    CGEventSource.secondsSinceLastEventType(
                        .combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
                },
                debugTools: debugTools)
        }
    }
}
