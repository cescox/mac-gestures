import AppKit
import ContactSource
import Recogniser

// Set here too, so the accessory policy holds however the binary starts.
NSApplication.shared.setActivationPolicy(.accessory)

let log = ContactLog()
log.report(Trackpad.all())

// Each is told directly, never one through the other.
let menuBar = MenuBar()
let waking = Waking(alarm: TimerAlarm()) { recognition, time in
    menuBar.record(recognition)
    log.report(recognition, at: time)
}

let source = ContactSource(
    report: { frame in
        menuBar.record(frame)
        log.report(frame)
        waking.ingest(frame)
    },
    notice: { notice in
        menuBar.record(notice)
        log.report(notice)
        // The one notice the recogniser must act on: its state is keyed on trackpad numbers the
        // source has just dropped.
        if case .trackpadsForgotten = notice { waking.forgetTrackpads() }
    }
)

let listening = Listening(start: { source.start() })
menuBar.listening = listening

NSApplication.shared.run()
