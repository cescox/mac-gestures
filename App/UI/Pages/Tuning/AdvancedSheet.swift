import AppKit
import SwiftUI

/// The thresholds behind *Advanced*. Dismissed, not confirmed: every slider has already written
/// through `SettingsStore`.
struct AdvancedSheet: View {
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(\.dismiss) private var dismiss

    private var settings: Binding<RecognitionSettings> {
        Bindable(settingsStore).settings.recognition
    }

    /// The narrowest width that wraps no more caption lines than a wider one; wider drives each
    /// title from its slider.
    private static let width: CGFloat = 500

    /// Its labels are the widest reading each row can produce; the `Text` uses this same font or
    /// the widest row clips.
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
        SheetLayout(width: Self.width) {
            Text(Self.title)
                .font(.headline)
        } content: {
            Form {
                // Greyed, not hidden, while a switch is off: the switch is on the page behind.
                ThresholdGroup.advanced.sections(
                    writing: settings, readings: Self.readings, hidesIgnoredSliders: false)
            }
            .fitted()
        } buttons: {
            RestoreDefaultsButton(group: ThresholdGroup.advanced, settings: settings)
            Spacer()
            DoneButton { dismiss() }
        }
    }

    private static let title = String(
        localized: "Advanced", comment: "Heading of Tuning's sheet of the thresholds behind Advanced: finger timing, tap length, finger drift and the ignored border.")
}
