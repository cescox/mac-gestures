import SwiftUI
import Recognition
import Trackpads

/// Tap Tuning: the pad, alive, a line saying what the engine made of it, and every threshold it
/// judges by underneath. The pad and readout are pinned and the controls scroll under them, so what
/// the engine made of a tap stays visible while a threshold is moved.
struct TapTuningPage: View {
    let monitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening
    let settingsStore: SettingsStore

    var body: some View {
        PageLayout {
            VStack {
                LivePad(
                    monitor: monitor, reported: reported,
                    thresholds: settingsStore.settings.thresholds)
                Readout(monitor: monitor, reported: reported, listening: listening)
                    .frame(width: Pad.drawnSize.width, alignment: .center)
            }
        } content: {
            ThresholdControls(settingsStore: settingsStore)
        }
    }
}
