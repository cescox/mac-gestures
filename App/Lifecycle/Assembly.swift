import AppKit
import Clocks
import Recognition
import Recordings
import Trackpads

/// Every part of the app, built in the one order that works and held for the life of the process.
/// Built once, by the app's delegate: a SwiftUI `App` struct may be created more than once.
/// Everything here outlives every window: a closure handed to one that holds the window pins it,
/// and all it draws, until the Mac restarts. Watch through `onEveryChange`, which captures nothing.
@MainActor
final class Assembly {
    let listening: Listening
    let permission: AccessibilityPermission
    let trackpadMonitor: TrackpadMonitor
    let settingsStore: SettingsStore
    let reported: Reported
    let boundActions: BoundActions
    let systemGestures: SystemGestures
    /// Debug builds only; nil in a release build.
    let summary: StatusMenuDebug?
    /// Nil in a release build, and when Application Support cannot be reached.
    let recording: Recording.Writer?
    let onboarding: Onboarding?
    /// The keys that mark the recording from anywhere; held only so the monitors stay installed.
    private var marker: Any?

    private let log: TrackpadLog
    /// Held because the monitor's outcome closure calls it; nothing else reaches it.
    private let performer: Performer

    /// The settings window while it is open, and nothing between times. Built on the first ask,
    /// since most launches of a login item never open it.
    private var settings: Window?

    init() {
        // Before every read below, and before any window looks up the frame it was left at.
        #if DEBUG
        CleanLaunch.hideWhatIsStored()
        #endif

        // Before anything that judges by a setting: Debug Logging off must also silence the
        // registry line.
        let loaded = SettingsStore.load(from: .standard)

        log = TrackpadLog()
        log.isOn = loaded.isLogging
        log.report(Trackpad.all())

        // Debug builds only: the summary and the recording are scaffolding, and these blocks are
        // the one place that decides it.
        #if DEBUG
        summary = StatusMenuDebug()
        recording = Recording.inApplicationSupport().map { Recording.Writer($0) }
        recording?.isOn = loaded.isRecording
        // Tapping Control and Shift together marks the recording with one hand on the trackpad.
        // Both, not Shift alone, since typing presses Shift. Two monitors, one chord: a global
        // monitor hears only what is sent to other apps, so the app's own window needs the local
        // one.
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
        marker = [
            NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: watch),
            NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { watch($0); return $0 },
        ]
        #else
        summary = nil
        recording = nil
        #endif

        reported = Reported()

        // Which gestures macOS has, before the store that answers by it. The same object the window
        // gets, so a gesture withheld and a page saying why cannot disagree.
        systemGestures = SystemGestures()
        // Before the monitor, because its outcome closure is where a gesture is performed from.
        boundActions = BoundActions(
            defaults: .standard, systemGestures: systemGestures,
            isMultiTapOn: loaded.thresholds.isMultiTapOn)

        // Captured as locals, here and below: a closure that captured `self` would be one the
        // monitor holds and this holds back.
        let boundActions = boundActions
        let log = log
        performer = Performer(
            boundActions: boundActions,
            perform: Posting.perform,
            withheld: { log.report(withheld: $0, by: $1.name, at: $2) }
        )

        let summary = summary
        let recording = recording
        let reported = reported
        let performer = performer
        // The monitor takes the loaded thresholds, not the shipped defaults. The claimed counts
        // reach it from `start()`, once there is a whole assembly to watch them from.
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
            performer.heard(outcome)
            summary?.record(outcome)
        }

        // Before `Listening`, which reads it: the launch read is honest only in a just-started
        // process.
        permission = AccessibilityPermission.live()

        // `isOn` starts wherever the store says: a relaunch with the switch left off must not
        // attempt the tap.
        let monitor = trackpadMonitor
        listening = Listening(
            start: { monitor.start() },
            stop: { monitor.stop() },
            clock: Clock(),
            isOn: loaded.isOn,
            permission: permission
        )

        // Built after `listening` so it can push into it: the store is what tells `Listening` when
        // the app is switched on or off.
        let listening = listening
        settingsStore = SettingsStore(
            defaults: .standard,
            loaded: loaded,
            pushThresholds: { monitor.set(thresholds: $0) },
            pushMultiTap: { boundActions.isMultiTapOn = $0 },
            pushOn: { $0 ? listening.switchOn() : listening.switchOff() },
            pushLogging: { log.isOn = $0 },
            pushRecording: { recording?.isOn = $0 }
        )

        // Decided once, here; a window opened later in the run shows the banner instead.
        onboarding = Onboarding(
            permission: permission, isOn: loaded.isOn, boundActions: boundActions,
            systemGestures: systemGestures, defaults: .standard,
            bringToFront: { NSApp.takeTheForeground() })
    }

    /// Puts the tap in the run loop, and opens the window if this launch owes an onboarding. Last:
    /// the tap must reach the run loop only once everything its events arrive at has been built.
    /// The tap is attempted unconditionally and `Listening` refuses it: a tap created without a
    /// grant raises the Input Monitoring prompt.
    func start() {
        if onboarding != nil {
            showSettings()
        }
        onEveryChange(self) { assembly in
            assembly.trackpadMonitor.set(claimed: assembly.boundActions.claimed)
        }
        listening.attempt()
        Task { await permission.askAgain() }
    }

    func showSettings() {
        let window = settings ?? Window(
            listening: listening, permission: permission,
            trackpadMonitor: trackpadMonitor, reported: reported, settingsStore: settingsStore,
            boundActions: boundActions, systemGestures: systemGestures, recording: recording,
            whenClosed: { [weak self] in self?.settings = nil })
        settings = window
        window.show()
        // After `show`, so the sheet arrives with the window, not under one still being built.
        if let onboarding, onboarding.step != nil {
            OnboardingSheet.raise(onboarding, over: window)
        }
    }
}
