import SwiftUI
import struct Recognition.Thresholds

/// Tap Tuning's own rows, a box per switch, and the button that opens the rest.
/// Tap speed is drawn only while Multiple taps is on; its value is kept and comes back.
/// Binds to the owner and builds no `Thresholds` of its own: a fresh one would carry defaults.
struct ThresholdControls: View {
    @Bindable var settingsStore: SettingsStore

    @State private var showingAdvanced = false

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    SwitchRow(tapSwitch: .multiTap, thresholds: $settingsStore.settings.thresholds)
                    if TapThreshold.multiTapInterval.isInForce(in: settingsStore.settings.thresholds) {
                        tapSpeedRow
                    }
                }
                Section {
                    SwitchRow(tapSwitch: .palmGuard, thresholds: $settingsStore.settings.thresholds)
                }
            }
            .boxed()
            // Below the boxes: neither is a setting, so a row inside a box would read as one.
            HStack {
                ThresholdDefaultsButton(
                    group: ThresholdGroup.onThePage,
                    thresholds: $settingsStore.settings.thresholds,
                    question: Text(
                        "Restore this page to its defaults?",
                        comment: """
                            Title of the alert confirming the reset of Tap Tuning's own three \
                            settings: the Multiple taps switch, the Tap speed slider and the \
                            Ignore palm brushes switch.
                            """
                    ),
                    message: Text(
                        "Advanced is not affected.",
                        comment: """
                            Body of the alert confirming the reset of Tap Tuning's own three \
                            settings. Says only what is not affected: the four thresholds behind \
                            the Advanced button have a reset of their own.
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

    /// Tap speed: the slider, its ends and its caption. Drawn only while its switch is on.
    private var tapSpeedRow: some View {
        VStack(alignment: .leading) {
            LabeledContent {
                // Icons beside the track, words under it, as macOS labels Double-click speed.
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

/// One switch as a row: a switch where the slider would be, and the caption under it.
/// The `Toggle` carries the title, so VoiceOver reads the switch by name and state.
private struct SwitchRow: View {
    let tapSwitch: TapSwitch
    @Binding var thresholds: Thresholds

    var body: some View {
        VStack(alignment: .leading) {
            Toggle(tapSwitch.title, isOn: isOn)
            Text(tapSwitch.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { tapSwitch.isOn(in: thresholds) },
            set: { tapSwitch.set($0, in: &thresholds) }
        )
    }
}
