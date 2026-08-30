import AppKit
import SwiftUI
import struct Recognition.Thresholds

/// The three thresholds behind *Advanced*: what a tap is judged by, less the Tap speed on the page.
/// A `Form` of its own: a grouped form draws dividers between rows, an expanding section does not.
/// Dismissed, not confirmed: every slider has already written through `SettingsStore`.
struct AdvancedThresholds: View {
    @Bindable var settingsStore: SettingsStore

    @Environment(\.dismiss) private var dismiss

    /// Width must be stated: a `Slider` stretches to whatever it is handed. 500 is the narrowest
    /// width that wraps no more caption lines than any wider one; editing a caption can move that.
    /// Wider drives each title further from its slider.
    private static let width: CGFloat = 500

    var body: some View {
        // Zero: every piece brings its own gap, and one stack spacing would add to all of them.
        VStack(spacing: 0) {
            // Titled with a line under it saying what these are for, as Accessibility's Dwell
            // Corners is.
            VStack(alignment: .leading) {
                Text("Advanced", comment: "Heading of Tap Tuning's sheet of thresholds a tap is judged by.")
                    .font(.headline)
                Text(
                    "How \(Bundle.main.name) decides whether what you did was a tap. Change these if your taps are being missed or refused.",
                    comment: "The line under Tap Tuning's Advanced heading, saying what the three sliders below it are for. %@ is the app's name."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scenePadding([.horizontal, .top])

            Form {
                Section {
                    ForEach(TapThreshold.advanced, id: \.self) { threshold in
                        ThresholdRow(threshold: threshold, thresholds: $settingsStore.settings.thresholds)
                    }
                }
            }
            .formStyle(.grouped)
            // As tall as what is in it: a stated height would promise how long every caption is in
            // every language.
            .fixedSize(horizontal: false, vertical: true)

            // Nothing added above the rule: the form's inset below its box is already the gap
            // wanted.
            Divider()
            HStack {
                ThresholdDefaultsButton(
                    group: TapThreshold.advanced,
                    thresholds: $settingsStore.settings.thresholds,
                    question: Text(
                        "Restore the default values?",
                        comment: "Title of the alert confirming Tap Tuning's Advanced reset."
                    ),
                    message: Text(
                        "The three values here go back to what \(Bundle.main.name) ships with. Tap speed is not affected.",
                        comment: """
                            Body of the alert confirming Tap Tuning's Advanced reset. Says what is \
                            not affected because Tap speed is on the page behind this sheet and has \
                            a reset of its own. %@ is the app's name.
                            """
                    )
                )
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Done", comment: "Closes Tap Tuning's Advanced sheet.")
                }
                .keyboardShortcut(.defaultAction)
            }
            .scenePadding(.horizontal)
            .padding(.vertical)
        }
        .frame(width: Self.width)
    }
}

/// One threshold as a row: the slider, its reading, the two ends named, and a line on what it does.
/// End labels sit under the track, as System Settings puts words, with icons inline.
private struct ThresholdRow: View {
    let threshold: TapThreshold
    @Binding var thresholds: Thresholds

    /// SwiftUI exposes the `HStack` gap nowhere; the padding below reconstructs it.
    private static let besideTheReading: CGFloat = 8

    /// The column a reading sits in, so every track ends at the same edge whatever its row says.
    /// Its labels are the widest reading each row can produce. Drawn in this very font: measuring
    /// in the proportional face comes up short and clips the widest row. Computed, as an `NSFont`
    /// is not `Sendable`.
    private static var readings: Column {
        Column(
            font: .monospacedDigitSystemFont(
                ofSize: NSFont.preferredFont(forTextStyle: .body).pointSize,
                weight: .regular
            ),
            labels: TapThreshold.advanced.map { $0.reading($0.scale.range.upperBound) }
        )
    }

    var body: some View {
        // The gap under the track matches what macOS leaves under its own sliders, tick dots
        // included. Under the row nothing is stated: the framework's own gap stands.
        let column = Self.readings
        VStack(alignment: .leading) {
            LabeledContent {
                VStack(spacing: 2) {
                    HStack {
                        Slider(value: value, in: threshold.scale.range, step: threshold.scale.step)
                        Text(threshold.reading(threshold.displayed(in: thresholds)))
                            .foregroundStyle(.secondary)
                            .font(column.drawn)
                            .frame(width: column.width, alignment: .trailing)
                    }
                    HStack {
                        Text(threshold.ends.strict)
                        Spacer()
                        Text(threshold.ends.forgiving)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    // Under the track alone, so the two words land at its ends, not the row's: the
                    // reading's column is not part of the slider.
                    .padding(.trailing, column.width + Self.besideTheReading)
                }
            } label: {
                Text(threshold.title)
            }
            Text(threshold.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var value: Binding<Double> {
        threshold.scale.position(of: Binding(
            get: { threshold.displayed(in: thresholds) },
            set: { threshold.set($0, in: &thresholds) }
        ))
    }
}

