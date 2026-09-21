import SwiftUI
import Recognition
import Trackpads

/// Tuning: the pad, alive, a line saying what the engine made of it, and every threshold
/// underneath.
/// The pad and readout are pinned and the controls scroll, so a verdict stays visible while a
/// threshold moves.
struct TuningPage: View {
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
                    .frame(width: Pad.Glass.full.width, alignment: .center)
            }
        } content: {
            ThresholdControls(settingsStore: settingsStore)
        }
    }
}
