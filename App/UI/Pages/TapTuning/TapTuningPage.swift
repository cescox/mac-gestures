import SwiftUI
import Recognition
import Trackpads

/// Tap Tuning: the pad, alive, and a line saying what the engine made of it. Marks follow fingers;
/// a deliberate tap pulses where they were while the line counts it into a gesture or says why not.
struct TapTuningPage: View {
    let monitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening

    var body: some View {
        // No spacing stated: SwiftUI's default is already the gap macOS leaves between blocks of a
        // pane.
        VStack {
            LivePad(monitor: monitor, reported: reported)
            Readout(monitor: monitor, reported: reported, listening: listening)
                .frame(width: Pad.drawnSize.width, alignment: .center)
        }
    }
}
