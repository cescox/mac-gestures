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
    let reported: Reported
    /// Debug builds only; nil in a release build.
    let summary: DebugSummary?
    /// Nil in a release build, and when Application Support cannot be reached.
    let recording: Recording.Writer?

    private let log: TrackpadLog

    /// The settings window while it is open, and nothing between times. Built on the first ask,
    /// since most launches of a login item never open it.
    private var settings: Window?

    init() {
        log = TrackpadLog()
        log.report(Trackpad.all())

        // Debug builds only: the summary and the recording are scaffolding, and these blocks are
        // the one place that decides it.
        #if DEBUG
        summary = DebugSummary()
        recording = Recording.inApplicationSupport().map { Recording.Writer($0) }
        recording?.isOn = true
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
        trackpadMonitor = TrackpadMonitor(
            thresholds: Thresholds(),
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

        let monitor = trackpadMonitor
        listening = Listening(
            start: { monitor.start() },
            stop: { monitor.stop() },
            clock: Clock()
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
    }

    /// Puts the tap in the run loop. Last, deliberately: the tap reaches the run loop only once
    /// everything a sample or a notice arrives at has been built.
    func start() {
        listening.attempt()
        Task { await inputMonitoring.askAgain() }
    }

    func showSettings() {
        if settings == nil {
            settings = Window(
                listening: listening,
                trackpadMonitor: trackpadMonitor,
                reported: reported,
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
