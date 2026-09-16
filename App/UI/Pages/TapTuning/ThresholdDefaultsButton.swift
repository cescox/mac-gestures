import SwiftUI
import struct Recognition.Thresholds

/// Restore Defaults for one group of thresholds. The group is named once, so what a press restores
/// and what greys the button cannot differ.
struct ThresholdDefaultsButton: View {
    let group: ThresholdGroup
    @Binding var thresholds: Thresholds
    let question: Text
    let message: Text

    var body: some View {
        RestoreDefaultsButton(
            isShipped: group.allAreShipped(in: thresholds),
            question: question,
            message: message,
            restore: { group.restoreDefaults(in: &thresholds) }
        )
    }
}
