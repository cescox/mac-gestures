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
// drives the sensor, and the status item reads `Listening`.
let trackpadMonitor = TrackpadMonitor(alarm: TimerAlarm())
let sensor = TrackpadSensor(report: trackpadMonitor.ingest, notice: trackpadMonitor.notice)

// Stopping announces `.trackpadsForgotten`, which the notice above answers, so off means off.
let listening = Listening(start: { sensor.start() }, stop: { sensor.stop() }, retry: TimerRetry())
let statusItem = StatusItem(listening: listening)

// Each permanent listener is told directly, never one through the other. `permanent` is for a
// listener that lives as long as the app; one that comes and goes subscribes.
trackpadMonitor.permanent(frame: log.report, notice: log.report, recognition: log.report)
trackpadMonitor.permanent(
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
