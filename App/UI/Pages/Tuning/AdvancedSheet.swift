import AppKit
import SwiftUI
import struct Recognition.Thresholds

/// The thresholds behind *Advanced*. Dismissed, not confirmed: every slider has already written
/// through `SettingsStore`.
struct AdvancedSheet: View {
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(\.dismiss) private var dismiss

    /// Bound through the store so each write reaches the engine.
    private var thresholds: Binding<Thresholds> {
        Bindable(settingsStore).settings.thresholds
    }

    /// Kept narrow so a row's title stays close to its slider. 500 is the narrowest width that
    /// wraps no more caption lines than any wider one; editing a caption can move that.
    private static let width: CGFloat = 500

    /// The column the readings sit in, so every track ends at one edge whatever its row says.
    /// Measured in the font the `Text` draws, or the widest row clips. Computed, not stored:
    /// `NSFont` is not `Sendable`.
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
        SheetLayout(title: Self.title, width: Self.width) {
            Form {
                // Greyed, not hidden, while a switch is off: the switch is on the page behind.
                ThresholdGroup.advanced.sections(
                    writing: thresholds, readings: Self.readings, hidesIgnoredSliders: false)
            }
            .formStyle(.grouped)
            // As tall as what is in it: a stated height would promise how long every caption is in
            // every language.
            .fixedSize(horizontal: false, vertical: true)
        } buttons: {
            RestoreDefaultsButton(group: ThresholdGroup.advanced, thresholds: thresholds)
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("Done", comment: "Closes a sheet: Tuning's Advanced sheet, whose changes have already taken effect, and a gesture's sheet, keeping the action chosen in it.")
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private static let title = String(
        localized: "Advanced", comment: "Heading of Tuning's sheet of the thresholds behind Advanced: finger timing, tap length, finger drift and the ignored border.")
}
