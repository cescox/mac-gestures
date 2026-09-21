import AppKit
import SwiftUI
import struct Recognition.Thresholds

/// The four thresholds behind *Advanced*, one row per slider.
/// Every slider writes through `SettingsStore` at once, so there is nothing to confirm or cancel.
struct AdvancedThresholds: View {
    @Bindable var settingsStore: SettingsStore

    @Environment(\.dismiss) private var dismiss

    /// Width has to be stated, height does not: a sheet is given no space to adapt to and a
    /// `Slider` stretches to fill it. 500 is the narrowest width that wraps no more caption lines
    /// than any wider; editing a caption can move that.
    private static let width: CGFloat = 500

    var body: some View {
        // Zero: every piece brings its own gap, and one stack spacing would add to all of them.
        VStack(spacing: 0) {
            Text("Advanced", comment: "Heading of Tuning's sheet of thresholds a tap is judged by.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .scenePadding([.horizontal, .top])

            Form {
                // Identified by its sliders: two headings could translate alike.
                ForEach(ThresholdGroup.advancedBoxes, id: \.sliders) { box in
                    Section {
                        ForEach(box.sliders, id: \.self) { threshold in
                            ThresholdRow(threshold: threshold, thresholds: $settingsStore.settings.thresholds)
                        }
                    } header: {
                        Text(box.title)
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
                RestoreDefaultsButton(
                    group: ThresholdGroup.advanced,
                    thresholds: $settingsStore.settings.thresholds,
                    question: Text(
                        "Restore the default values?",
                        comment: "Title of the alert confirming Tuning's Advanced reset."
                    ),
                    message: Text(
                        "The page behind is not affected.",
                        comment: """
                            Body of the alert confirming Tuning's Advanced reset. Says only \
                            what is not affected: the two switches and Tap speed on the page \
                            behind this sheet have a reset of their own.
                            """
                    )
                )
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Done", comment: "Closes Tuning's Advanced sheet.")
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
    let threshold: ThresholdSlider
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
            labels: ThresholdGroup.advanced.sliders.map { $0.reading($0.scale.range.upperBound) }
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
                            .foregroundStyle(wordsStyle)
                            .font(column.drawn)
                            .frame(width: column.width, alignment: .trailing)
                    }
                    if let ends = threshold.ends {
                        HStack {
                            Text(ends.low)
                            Spacer()
                            Text(ends.high)
                        }
                        .font(.caption)
                        .foregroundStyle(wordsStyle)
                        // Under the track alone, so the words land at its ends, not the row's.
                        .padding(.trailing, column.width + Self.besideTheReading)
                    }
                }
            } label: {
                Text(threshold.title)
                    .foregroundStyle(titleStyle)
            }
            Text(threshold.caption)
                .font(.caption)
                .foregroundStyle(wordsStyle)
        }
        // Greyed, not hidden: its switch is on another surface, and rows tied to an unseen control
        // read as broken.
        .disabled(!isInForce)
    }

    private var isInForce: Bool { threshold.isInForce(in: thresholds) }

    /// `disabled` alone greys the knob and leaves every `Text` at full strength, so the words are
    /// greyed here or the row reads half-disabled.
    private var titleStyle: HierarchicalShapeStyle { isInForce ? .primary : .tertiary }
    private var wordsStyle: HierarchicalShapeStyle { isInForce ? .secondary : .tertiary }

    private var value: Binding<Double> { threshold.position(in: $thresholds) }
}

