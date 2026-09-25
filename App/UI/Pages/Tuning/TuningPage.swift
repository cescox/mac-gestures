import SwiftUI
import Recognition
import Trackpads

/// Tuning: the pad, alive, a line saying what the engine made of it, and every threshold
/// underneath.
/// The pad and readout are pinned and the controls scroll, so a verdict stays visible while a
/// threshold moves.
struct TuningPage: View {
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        PageLayout {
            VStack {
                LivePad(palmGuard: settingsStore.settings.thresholds.palmGuard)
                Readout()
                    .frame(width: Pad.Glass.full.width, alignment: .center)
            }
        } content: {
            ThresholdControls()
        }
    }
}
