import SwiftUI

/// Tap Tuning's own rows: Tap speed, the palm-brush switch, and the button that opens the rest.
/// Binds to the owner and builds no `Thresholds` of its own: a fresh one would carry defaults, not
/// what a slider was set to.
struct ThresholdControls: View {
    @Bindable var settingsStore: SettingsStore

    @State private var showingAdvanced = false

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    // Inside the row, as `ThresholdRow` draws the others; a section footer would
                    // sit outside the box.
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
                    VStack(alignment: .leading) {
                        Toggle(TapSwitch.palmGuard.title, isOn: isPalmGuardOn)
                        Text(TapSwitch.palmGuard.caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .boxed()
            // Below the box: neither is a setting, so a row inside it would read as one.
            HStack {
                ThresholdDefaultsButton(
                    group: ThresholdGroup.onThePage,
                    thresholds: $settingsStore.settings.thresholds,
                    question: Text(
                        "Restore Tap speed and Ignore palm brushes to their defaults?",
                        comment: "Title of the alert confirming the reset of Tap Tuning's own two settings, Tap speed and the Ignore palm brushes switch."
                    ),
                    message: Text(
                        "Tap speed and Ignore palm brushes go back to what \(Bundle.main.name) ships with. The values behind Advanced are not affected.",
                        comment: """
                            Body of the alert confirming the reset of Tap Tuning's own two settings. \
                            Says what is not affected because the four thresholds behind Advanced \
                            have a reset of their own. %@ is the app's name.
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
            .scenePadding([.horizontal, .top])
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

    private var isPalmGuardOn: Binding<Bool> {
        Binding(
            get: { TapSwitch.palmGuard.isOn(in: settingsStore.settings.thresholds) },
            set: { TapSwitch.palmGuard.set($0, in: &settingsStore.settings.thresholds) }
        )
    }
}
