import SwiftUI
import struct Recognition.Thresholds

/// Tuning's own rows, as `ThresholdGroup.onThePage` lists them, and the button that opens the rest.
/// Binds to the owner: a fresh `Thresholds` would carry defaults.
struct ThresholdControls: View {
    @Environment(SettingsStore.self) private var settingsStore

    @State private var showingAdvanced = false

    /// Bound through the store so each write reaches the engine.
    private var thresholds: Binding<Thresholds> {
        Bindable(settingsStore).settings.thresholds
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                // No readings: Tap speed's ends are a picture, as macOS draws Double-click speed.
                // Its switch is the row above it, so it goes while that is off.
                ThresholdGroup.onThePage.sections(
                    writing: thresholds, readings: nil, hidesIgnoredSliders: true)
            }
            .boxed()
            // Below the boxes: neither is a setting, so a row inside a box would read as one.
            HStack {
                RestoreDefaultsButton(group: ThresholdGroup.onThePage, thresholds: thresholds)
                Spacer()
                Button {
                    showingAdvanced = true
                } label: {
                    Text(
                        "Advanced…",
                        comment: """
                            Tuning's button opening the sheet of thresholds a tap is judged by. \
                            The trailing ellipsis is macOS's convention for a button that opens a \
                            dialog, and belongs in every translation.
                            """
                    )
                }
            }
            .scenePadding([.horizontal, .top])
        }
        .sheet(isPresented: $showingAdvanced) {
            AdvancedThresholds()
        }
    }
}
