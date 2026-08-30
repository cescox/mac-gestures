import SwiftUI
import Recognition
import Trackpads

/// Tap Tuning: the pad, alive, a line saying what the engine made of it, and every threshold it
/// judges by underneath: move one and the very next tap is judged by the new value. Nothing
/// scrolls: `ThresholdControls` fixes its `Form` to the one row left on the page.
struct TapTuningPage: View {
    let monitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening
    let settingsStore: SettingsStore

    var body: some View {
        // Zero: `ThresholdControls` opens with a `Form` carrying its own top inset, which spacing
        // would add to.
        VStack(spacing: 0) {
            VStack {
                LivePad(monitor: monitor, reported: reported)
                Readout(monitor: monitor, reported: reported, listening: listening)
                    .frame(width: Pad.drawnSize.width, alignment: .center)
            }
            ThresholdControls(settingsStore: settingsStore)
        }
    }
}
