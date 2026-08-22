import AppKit
import Clocks
import Logging
import TrackpadMonitor
import TrackpadSensor

// The resting policy: `StatusItem` raises it to `.regular` while the settings window is open.
NSApplication.shared.setActivationPolicy(.accessory)
MainMenu.install()

let log = TrackpadLog()
log.report(Trackpad.all())

// Built in dependency order: the monitor stands alone, the sensor reports into it, `Listening`
// drives the sensor, and the status item reads `Listening` and hands the monitor to the window.
let trackpadMonitor = TrackpadMonitor(alarm: TimerAlarm())
let sensor = TrackpadSensor(report: trackpadMonitor.ingest, notice: trackpadMonitor.notice)

// Stopping announces `.trackpadsForgotten`, which the notice above answers, so off means off.
let listening = Listening(start: { sensor.start() }, stop: { sensor.stop() }, retry: TimerRetry())
let statusItem = StatusItem(listening: listening, trackpadMonitor: trackpadMonitor)

// Each listener is told directly. Neither token is kept, so these live as long as the app; a
// listener that comes and goes spends its token when it goes.
_ = trackpadMonitor.subscribe(frame: log.report, notice: log.report, recognition: log.report)
_ = trackpadMonitor.subscribe(
    frame: statusItem.record,
    notice: statusItem.record,
    recognition: statusItem.record
)

// Asked at launch, when preflight can be trusted, and not inside `Listening`, so that starting one
// raises no system prompt.
if !InputMonitoring.isGranted { InputMonitoring.request() }

// Last, deliberately: the tap enters the run loop only once everything a frame or notice reaches is
// built.
listening.attempt()

NSApplication.shared.run()
