import AppKit
import Clocks
import ContactSource
import Logging
import Recogniser

// The resting policy: `StatusItem` raises it to `.regular` while the settings window is open.
NSApplication.shared.setActivationPolicy(.accessory)
MainMenu.install()

let log = ContactLog()
log.report(Trackpad.all())

// Each is told directly, never one through the other.
let statusItem = StatusItem()
let waking = Waking(alarm: TimerAlarm()) { recognition, time in
    statusItem.record(recognition)
    log.report(recognition, at: time)
}

let source = ContactSource(
    report: { frame in
        statusItem.record(frame)
        log.report(frame)
        waking.ingest(frame)
    },
    notice: { notice in
        statusItem.record(notice)
        log.report(notice)
        // The one notice the recogniser must act on: its state is keyed on trackpad numbers the
        // source has just dropped.
        if case .trackpadsForgotten = notice { waking.forgetTrackpads() }
    }
)

// Asked at launch, when preflight can be trusted, and not inside `Listening`, so that starting one
// raises no system prompt.
if !InputMonitoring.isGranted { InputMonitoring.request() }

// Stopping announces `.trackpadsForgotten`, which the notice above answers, so off means off.
let listening = Listening(start: { source.start() }, stop: { source.stop() }, retry: TimerRetry())
statusItem.listening = listening

// Last, deliberately: the tap enters the run loop only once everything a frame or notice reaches is
// built.
listening.attempt()

NSApplication.shared.run()
