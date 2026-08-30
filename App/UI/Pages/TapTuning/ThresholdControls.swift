import SwiftUI

/// Tap Tuning's own row: Tap speed, the one threshold set on the page itself, and the button that
/// opens the rest. Binds to the owner and constructs nothing: a fresh `Thresholds()` would carry
/// the shipped defaults, not what a slider was moved to. Only a restore constructs one. A change
/// reaches `TrackpadMonitor` through `settingsStore.settings.thresholds`'s own `didSet`.
struct ThresholdControls: View {
    @Bindable var settingsStore: SettingsStore

    @State private var showingAdvanced = false

    var body: some View {
        // Zero: the `Form` supplies its own inset above the button row, and a spacing would add to
        // it.
        VStack(spacing: 0) {
            Form {
                Section {
                    // Inside the row, against the title's leading edge, as `ThresholdRow` draws the
                    // others; a section footer would sit outside the box.
                    VStack(alignment: .leading) {
                        LabeledContent {
                            // Icons beside the track, words under it, as macOS labels Double-click
                            // speed.
                            HStack {
                                Self.icon("tortoise.fill")
                                Slider(
                                    value: tapSpeed,
                                    in: TapThreshold.multiTapInterval.scale.range,
                                    step: TapThreshold.multiTapInterval.scale.step
                                )
                                Self.icon("hare.fill")
                            }
                        } label: {
                            Text(TapThreshold.multiTapInterval.title)
                        }
                        Text(TapThreshold.multiTapInterval.caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
            // Below the box: neither is a setting, so a row inside it would read as one.
            HStack {
                ThresholdDefaultsButton(
                    group: TapThreshold.onThePage,
                    thresholds: $settingsStore.settings.thresholds,
                    question: Text(
                        "Restore the default Tap speed?",
                        comment: "Title of the alert confirming Tap Tuning's Tap speed reset."
                    ),
                    message: Text(
                        "Tap speed goes back to what \(Bundle.main.name) ships with. The values behind Advanced are not affected.",
                        comment: """
                            Body of the alert confirming Tap Tuning's Tap speed reset. Says what is \
                            not affected because the three thresholds behind Advanced have a reset \
                            of their own. %@ is the app's name.
                            """
                    )
                )
                Spacer()
                Button {
                    showingAdvanced = true
                } label: {
                    Text(
                        "Advanced…",
                        comment: """
                            Tap Tuning's button opening the sheet of thresholds a tap is judged by. \
                            The trailing ellipsis is macOS's convention for a button that opens a \
                            dialog, and belongs in every translation.
                            """
                    )
                }
            }
            .scenePadding(.horizontal)
        }
        .sheet(isPresented: $showingAdvanced) {
            AdvancedThresholds(settingsStore: settingsStore)
        }
    }

    /// Slow and fast, drawn as a picture beside the track, never as the slider's own min and max
    /// labels: those take a focus ring and a Tab stop.
    /// Hidden from assistive technology: a legend, not a value.
    private static func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    /// Slow at the left, fast at the right; the scale owns the reflection and its inverse.
    private var tapSpeed: Binding<Double> {
        TapThreshold.multiTapInterval.scale.position(of: Binding(
            get: { TapThreshold.multiTapInterval.displayed(in: settingsStore.settings.thresholds) },
            set: { TapThreshold.multiTapInterval.set($0, in: &settingsStore.settings.thresholds) }
        ))
    }
}
