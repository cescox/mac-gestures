import AppKit
import Clocks
import Logging
import Recognition
import Recordings
import Trackpads

/// Every part of the app, built in the one order that works and held for the life of the process.
/// Each step is here because of the step above it. Built once, by the app's delegate: a SwiftUI
/// `App` is a struct that may be created more than once, so nothing here may hang off one.
@MainActor
final class Assembly {
    let listening: Listening
    let inputMonitoring: InputMonitoring
    let trackpadMonitor: TrackpadMonitor
    let settingsStore: SettingsStore
    let reported: Reported
    /// Debug builds only; nil in a release build.
    let summary: DebugSummary?
    /// Nil in a release build, and when Application Support cannot be reached.
    let recording: Recording.Writer?

    private let log: TrackpadLog
    /// What was wrong at launch, if anything. Read once: only `start()` judges by it.
    private let denialAtLaunch: InputMonitoring.Denial?
    /// True once in the app's life on this Mac. Asked here because asking records the answer.
    private let isFirstLaunch: Bool

    /// Whether the permission sheet has been raised yet this run: owed once per run, not per
    /// window.
    private var permissionSheetShown = false

    /// The settings window while it is open, and nothing between times. Built on the first ask,
    /// since most launches of a login item never open it.
    private var settings: Window?

    init() {
        // Before anything that judges by a setting: Debug Logging off must also silence the
        // registry line.
        let loaded = SettingsStore.load(from: .standard)

        log = TrackpadLog()
        log.isOn = loaded.isLogging
        log.report(Trackpad.all())

        // Debug builds only: the summary and the recording are scaffolding, and these blocks are
        // the one place that decides it.
        #if DEBUG
        summary = DebugSummary()
        recording = Recording.inApplicationSupport().map { Recording.Writer($0) }
        recording?.isOn = loaded.isRecording
        #else
        summary = nil
        recording = nil
        #endif

        reported = Reported()

        // Captured as locals: a closure that captured `self` would be one the monitor holds and
        // this holds back.
        let summary = summary
        let recording = recording
        let log = log
        let reported = reported
        // The monitor takes the loaded thresholds, not the shipped defaults.
        trackpadMonitor = TrackpadMonitor(
            thresholds: loaded.thresholds,
            clock: Clock(),
            stream: { readings, samples, time in
                recording?.take(readings, at: time)
                log.report(samples, at: time)
                summary?.record(samples)
            },
            notice: { notice in
                log.report(notice)
                summary?.record(notice)
            }
        ) { outcome in
            log.report(outcome)
            recording?.mark(outcome)
            reported.heard(outcome)
            summary?.record(outcome)
        }

        // `isOn` starts wherever the store says: a relaunch with the switch left off must not
        // attempt the tap.
        let monitor = trackpadMonitor
        listening = Listening(
            start: { monitor.start() },
            stop: { monitor.stop() },
            clock: Clock(),
            isOn: loaded.isOn
        )

        // Built after `listening` so it can push into it: the store is what tells `Listening` when
        // the app is switched on or off.
        let listening = listening
        settingsStore = SettingsStore(
            defaults: .standard,
            loaded: loaded,
            pushThresholds: { monitor.set(thresholds: $0) },
            pushOn: { listening.isOn = $0 },
            pushLogging: { log.isOn = $0 },
            pushRecording: { recording?.isOn = $0 }
        )

        // The launch read of the permission: only a process that has not yet asked gets an honest
        // answer, and creating the tap below asks. A debug build can be told to answer no, for
        // every ask after the first as well, so a refusal is never contradicted by a later read.
        #if DEBUG
        let refused = CommandLine.arguments.contains("--refuse-input-monitoring")
        #else
        let refused = false
        #endif
        inputMonitoring = InputMonitoring(
            isGranted: refused ? false : InputMonitoring.askTheSystem(),
            ask: {
                if refused { return false }
                return await InputMonitoringChild.ask()
            },
            clock: Clock(),
            granted: listening.permissionGranted
        )

        denialAtLaunch = inputMonitoring.denial(whileOn: listening)
        isFirstLaunch = FirstLaunch.isThis(.standard)
    }

    /// Puts the tap in the run loop, and opens the window if this launch should. Last,
    /// deliberately: the tap reaches the run loop only once everything it reports to has been
    /// built. On a first launch without the permission the tap waits: creating it raises macOS's
    /// one-time dialog, which would fight the window. `InputMonitoring.allow` spends it instead.
    func start() {
        if isFirstLaunch || denialAtLaunch != nil {
            showSettings()
        }
        if !(isFirstLaunch && denialAtLaunch != nil) {
            listening.attempt()
        }
        Task { await inputMonitoring.askAgain() }
    }

    func showSettings() {
        if settings == nil {
            settings = Window(
                listening: listening,
                trackpadMonitor: trackpadMonitor,
                reported: reported,
                settingsStore: settingsStore,
                inputMonitoring: inputMonitoring,
                recording: recording,
                isPermissionSheetOwed: { [weak self] in self?.permissionSheetShown == false },
                whenPermissionSheetShown: { [weak self] in self?.permissionSheetShown = true },
                whenClosed: { [weak self] in
                    self?.settings = nil
                    // Back to the resting policy: the Dock icon belongs to the window, not the app.
                    NSApp.setActivationPolicy(.accessory)
                }
            )
        }

        // A real foreground app while the window is up: an accessory app owns neither the Dock icon
        // nor the menu bar.
        NSApp.setActivationPolicy(.regular)
        settings?.show()
    }

    func allow() {
        InputMonitoring.allow(listening)
    }
}
