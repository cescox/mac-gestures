import SwiftUI

/// Tuning: the pad, a line saying what the engine made of it, and every threshold underneath.
/// The pad and readout are pinned so a verdict stays visible while a threshold is moved. Rows
/// bind to the store and construct nothing: a fresh `RecognitionSettings()` would carry defaults.
struct TuningPage: View {
    @Environment(SettingsStore.self) private var settingsStore

    @State private var showingAdvanced = false

    private var settings: Binding<RecognitionSettings> {
        Bindable(settingsStore).settings.recognition
    }

    var body: some View {
        PageLayout {
            VStack {
                LivePad(palmGuard: settingsStore.settings.recognition.thresholds.palmGuard)
                Readout()
                    .frame(width: Pad.Glass.full.width, alignment: .center)
            }
        } content: {
            controls
        }
        .sheet(isPresented: $showingAdvanced) {
            AdvancedSheet()
        }
    }

    private var controls: some View {
        VStack(spacing: 0) {
            Form {
                // No readings: Tap speed's ends are a picture, as macOS draws Double-click speed.
                // Its switch is the row above it, so it goes while that is off.
                ThresholdGroup.onThePage.sections(
                    writing: settings, readings: nil, hidesIgnoredSliders: true)
            }
            .boxed()
            // Below the boxes: neither is a setting, one opens another place and one acts on the
            // page.
            HStack {
                RestoreDefaultsButton(group: ThresholdGroup.onThePage, settings: settings)
                Spacer()
                Button {
                    showingAdvanced = true
                } label: {
                    Text(
                        "Advanced…",
                        comment: """
                            Tuning's button opening the sheet of the thresholds behind Advanced: \
                            finger timing, tap length, finger drift and the ignored border. The \
                            trailing ellipsis is macOS's convention for a button that opens a \
                            dialog, and belongs in every translation.
                            """
                    )
                }
            }
            .scenePadding([.horizontal, .top])
        }
    }
}
