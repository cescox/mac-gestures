import SwiftUI
import Trackpads

/// Tap Tuning: the pad, alive. Put fingers on the trackpad and marks follow them; tap deliberately
/// and the tap pulses where your fingers were.
struct TapTuningPage: View {
    let monitor: TrackpadMonitor
    let reported: Reported

    var body: some View {
        LivePad(monitor: monitor, reported: reported)
    }
}
