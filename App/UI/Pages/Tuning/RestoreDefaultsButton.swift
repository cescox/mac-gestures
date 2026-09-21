import SwiftUI
import struct Recognition.Thresholds

/// Restore Defaults for one group of thresholds, and the question it asks first. Greyed when there
/// is nothing to restore.
/// It sits on the left of its row, never inside the box it resets: it puts values back rather than
/// moving on.
struct RestoreDefaultsButton: View {
    let group: ThresholdGroup
    @Binding var thresholds: Thresholds
    let question: Text
    let message: Text

    @State private var confirming = false

    /// One name, so one catalog entry: the key is shared, so a per-place comment could only
    /// describe one place.
    private static let title = String(
        localized: "Restore Defaults",
        comment: """
            Puts the settings of the view it is in back to their shipped values. Appears on \
            Tuning under Multiple taps, Tap speed and Ignore palm brushes, and again in the \
            Advanced sheet for the four thresholds there — and on each alert confirming one.
            """
    )

    var body: some View {
        Button {
            confirming = true
        } label: {
            Text(Self.title)
        }
        .disabled(group.allAreShipped(in: thresholds))
        .confirmationDialog(question, isPresented: $confirming) {
            Button(role: .destructive) {
                group.restoreDefaults(in: &thresholds)
            } label: {
                Text(Self.title)
            }
        } message: {
            message
        }
    }
}
