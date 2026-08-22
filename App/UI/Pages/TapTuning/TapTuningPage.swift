import SwiftUI
import TrackpadMonitor

/// Tap Tuning: the pad, alive. Put fingers on the trackpad and marks follow them; tap deliberately
/// and the tap pulses where your fingers were.
struct TapTuningPage: View {
    let monitor: TrackpadMonitor

    var body: some View {
        LivePad(monitor: monitor)
    }
}
