import AppKit
import ContactSource

// Set here too, so the accessory policy holds however the binary starts.
NSApplication.shared.setActivationPolicy(.accessory)

let log = ContactLog()
log.report(Trackpad.all())

// Each is told directly, never one through the other.
let menuBar = MenuBar()
let source = ContactSource(
    report: { frame in
        menuBar.record(frame)
        log.report(frame)
    },
    notice: { notice in
        menuBar.record(notice)
        log.report(notice)
    }
)

let listening = Listening(start: { source.start() })
menuBar.listening = listening

NSApplication.shared.run()
