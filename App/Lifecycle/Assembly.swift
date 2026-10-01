import AppKit
import Clocks
import Recognition
import Recordings
import Trackpads

/// Every part of the app, built in the one order that works and held for the life of the process.
/// Everything here outlives every window: a closure a window hands in that captures the window pins
/// it, rendering unseen, until the Mac restarts. Watch through `onEveryChange`, which takes its
/// owner as an argument, and hand these nothing that reaches back.
@MainActor
final class Assembly {
    let listening: Listening
    let permission: AccessibilityPermission
    let trackpadMonitor: TrackpadMonitor
    let settingsStore: SettingsStore
    let outcomes: Outcomes
    let boundActions: BoundActions
    let systemOptions: SystemOptions

    private let machine: Machine

    private var onboarding: Onboarding?

    /// Held only to keep it alive: AppKit removes a status item nobody holds.
    private var statusItem: StatusItem?

    var recording: Recording.Writer? { machine.recording }

    var debugLog: DebugLog? { machine.log }

    private var window: Window?

    private(set) lazy var statusMenu = StatusMenu(
        listening: listening, permission: permission, settingsStore: settingsStore,
        recording: recording, summary: machine.summary,
        showWindow: { [unowned self] in showWindow() })

    init(on machine: Machine) {
        self.machine = machine

        // Before anything that judges by a setting: Debug Logging off must also silence the
        // registry line.
        let loaded = SettingsStore.load(from: machine.defaults)

        let log = machine.log
        log?.isOn = loaded.isLogging
        log?.report(Trackpad.all())
        let recording = machine.recording
        recording?.isOn = loaded.isRecording
        let summary = machine.summary

        outcomes = Outcomes()

        // Which gestures macOS has, before the store that answers by it. The same object the window
        // gets, so a gesture withheld and a page saying why cannot disagree.
        systemOptions = machine.systemOptions
        // Before the monitor, because its outcome closure is where a gesture is performed from.
        boundActions = BoundActions(
            defaults: machine.defaults, systemOptions: systemOptions,
            isMultiTapOn: loaded.thresholds.isMultiTapOn)

        // Locals, not `self`: the closures outlive this initialiser, and capturing `self` would
        // make the monitor hold what holds it back.
        let boundActions = boundActions
        let performer = Performer(
            boundActions: boundActions,
            perform: Posting.perform,
            withheld: { log?.report(withheld: $0, by: $1, at: $2) }
        )
        let outcomes = outcomes
        // The loaded thresholds, not the shipped defaults: the engine never judges by unchosen
        // values.
        trackpadMonitor = TrackpadMonitor(
            thresholds: loaded.thresholds,
            clock: Clock(),
            stream: { readings, samples, time in
                recording?.take(readings, at: time)
                log?.report(samples, at: time)
                summary?.record(samples)
            },
            pressed: { press in recording?.take(press) },
            notice: { notice in
                log?.report(notice)
                summary?.record(notice)
            }
        ) { outcome in
            log?.report(outcome)
            recording?.mark(outcome)
            outcomes.heard(outcome)
            performer.heard(outcome)
            summary?.record(outcome)
        }

        permission = machine.permission

        // `isOn` starts wherever the store says: a relaunch with the switch left off must not
        // attempt the tap.
        let monitor = trackpadMonitor
        listening = Listening(
            start: { machine.startTaps(monitor) },
            stop: { machine.stopTaps(monitor) },
            clock: machine.retryClock,
            isOn: loaded.isOn,
            permission: permission
        )

        // Built after `listening` so it can push into it: the store is what tells `Listening` when
        // the app is switched on or off.
        let listening = listening
        settingsStore = SettingsStore(
            defaults: machine.defaults,
            loaded: loaded,
            pushThresholds: { monitor.set(thresholds: $0) },
            pushMultiTap: { boundActions.isMultiTapOn = $0 },
            pushOn: { $0 ? listening.switchOn() : listening.switchOff() },
            pushLogging: { log?.isOn = $0 },
            pushRecording: { recording?.isOn = $0 }
        )

        // Last, because each watch takes the assembly whole. Claimed counts are told to the monitor
        // before `start()` attempts the tap, and whenever they move.
        onEveryChange(self) { assembly in
            let bound = assembly.boundActions
            assembly.trackpadMonitor.set(
                claims: Claims(scrolls: bound.claimedScrolls, clicks: bound.claimedClicks))
        }
    }

    func owedOnboarding() -> Onboarding? {
        Onboarding(
            permission: permission, isOn: listening.isOn, boundActions: boundActions,
            systemOptions: systemOptions, defaults: machine.defaults,
            bringToFront: machine.bringToFront)
    }

    /// Puts the app in the menu bar and the tap in the run loop, last: the tap must reach the run
    /// loop only once everything its events arrive at has been built. The tap is attempted
    /// unconditionally and `Listening` refuses it: a tap created without a grant raises the Input
    /// Monitoring prompt.
    func start() {
        statusItem = StatusItem(listening: listening, menu: statusMenu)
        onboarding = owedOnboarding()
        if onboarding != nil {
            showWindow()
        }
        listening.attempt()
        Task { await permission.askAgain() }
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
    /// What the app asks of the Mac it runs on. `live()` is this Mac; a test hands in a stand-in
    /// for each.
    @MainActor
    struct Machine {
        let defaults: UserDefaults
        let systemOptions: SystemOptions
        let permission: AccessibilityPermission
        /// Starts and stops the monitor's event taps. A test's creates none: a tap made without a
        /// grant raises the Input Monitoring prompt.
        let startTaps: @MainActor (TrackpadMonitor) -> Bool
        let stopTaps: @MainActor (TrackpadMonitor) -> Void
        let retryClock: Scheduling
        let bringToFront: @MainActor () -> Void
        /// Debug builds only; nil in a release build.
        let log: DebugLog?
        /// Nil in a release build, and when Application Support cannot be reached.
        let recording: Recording.Writer?
        /// Debug builds only.
        let summary: DebugSummary?
        /// Held only so the monitors stay installed.
        let marker: Any?

        static func live() -> Machine {
            #if DEBUG
            CleanLaunch.hideWhatIsStored()
            let summary: DebugSummary? = DebugSummary()
            let log: DebugLog? = DebugLog()
            let recording = Recording.inApplicationSupport().map { Recording.Writer($0) }
            // Control and Shift together mark the recording without opening the menu, so a run can
            // be marked with one hand on the trackpad. Two modifiers, not one: typing presses Shift
            // often. A global monitor hears only keys sent to other apps, so a local one covers the
            // app's window.
            var chord = false
            let watch: (NSEvent) -> Void = { [recording] event in
                let held = event.modifierFlags.intersection([.control, .shift, .option, .command])
                if held == [.control, .shift] {
                    chord = true
                } else if !held.isSubset(of: [.control, .shift]) {
                    chord = false
                } else if held.isEmpty, chord {
                    chord = false
                    recording?.mark()
                }
            }
            let marker: Any? = [
                NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: watch),
                NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { watch($0); return $0 },
            ]
            #else
            let summary: DebugSummary? = nil
            let log: DebugLog? = nil
            let recording: Recording.Writer? = nil
            let marker: Any? = nil
            #endif

            return Machine(
                defaults: .standard,
                systemOptions: SystemOptions(),
                permission: .live(),
                startTaps: { $0.start() },
                stopTaps: { $0.stop() },
                retryClock: Clock(),
                bringToFront: { NSApp.takeTheForeground() },
                log: log,
                recording: recording,
                summary: summary,
                marker: marker)
        }
    }
}
