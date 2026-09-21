import AppKit
import Clocks
import Logging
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
    /// The keys that mark the recording from anywhere; held only so the monitors stay installed.
    private var marker: Any?

    private let log: TrackpadLog
    /// Held because the monitor's outcome closure calls it; nothing else reaches it.
    private let performer: Performer
    /// Whether the permission was stopping the app at launch. Read once: only `start()` judges by
    /// it.
    private let isDeniedAtLaunch: Bool
    /// True once in the app's life on this Mac. Asked here because asking records the answer.
    private let isFirstLaunch: Bool

    /// Whether the permission sheet has been raised yet this run: owed once per run, not per
    /// window.
    private var permissionSheetShown = false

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
        systemGestures = SystemGestures(
            trackpad: SystemGestures.builtInTrackpadDomain, dock: SystemGestures.dockDomain)
        // Before the monitor, because its outcome closure is where a gesture is performed from.
        boundActions = BoundActions(defaults: .standard, systemGestures: systemGestures)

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

        // First of the pair, because `Listening` below asks it whether it may start. The launch
        // read is taken here and never again: it is honest only in a process that has just started.
        // A debug build can be told to answer no, for every read, so a refusal is not contradicted
        // by the next one.
        #if DEBUG
        let refused =
            ProcessInfo.processInfo.environment[AccessibilityPermission.refusalVariable] != nil
        #else
        let refused = false
        #endif
        permission = AccessibilityPermission(
            isTrusted: refused ? false : AccessibilityPermission.readTheSystem(),
            ask: {
                if refused { return false }
                return await PermissionChecker.check()
            },
            clock: Clock()
        )

        // `isOn` starts wherever the store says: a relaunch with the switch left off must not
        // attempt the tap. `isAllowed` is asked at every attempt, so switching the app on while
        // macOS has allowed nothing creates no tap either.
        let monitor = trackpadMonitor
        let permission = permission
        listening = Listening(
            start: { monitor.start() },
            stop: { monitor.stop() },
            clock: Clock(),
            isOn: loaded.isOn,
            isAllowed: { permission.isTrusted }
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

        // The second loop closed: `listening` asks the permission whether it may start, and this is
        // how it hears that the answer turned yes.
        permission.whenGranted = listening.permissionGranted

        isDeniedAtLaunch = permission.isDenied(whileOn: listening)
        isFirstLaunch = FirstLaunch.isThis(.standard)
    }

    /// Puts the tap in the run loop, and opens the window if this launch should. Last,
    /// deliberately: the tap reaches the run loop only once everything it reports to has been
    /// built. `Listening` refuses the tap without a grant. The claimed counts reach the monitor
    /// before the tap, and when they move.
    func start() {
        if isFirstLaunch || isDeniedAtLaunch {
            showSettings()
        }
        onEveryChange(self) { assembly in
            assembly.trackpadMonitor.set(claimed: assembly.boundActions.claimed)
        }
        listening.attempt()
        Task { await permission.askAgain() }
    }

    func showSettings() {
        if settings == nil {
            settings = Window(
                listening: listening, permission: permission,
                trackpadMonitor: trackpadMonitor, reported: reported, settingsStore: settingsStore,
                boundActions: boundActions, systemGestures: systemGestures, recording: recording,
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
        AccessibilityPermission.allow()
    }
}
