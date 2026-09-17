import SwiftUI

/// Restore Defaults, and the question it asks before acting. Greyed when there is nothing to
/// restore. One button for every surface with a reset, each handed only its own values, so the name
/// is true wherever it appears. On the left of its row, never inside the box it resets: it puts
/// values back rather than moving on.
struct RestoreDefaultsButton: View {
    let isShipped: Bool
    let question: Text
    let message: Text
    let restore: () -> Void

    @State private var confirming = false

    /// One name, so one catalog entry: the key is shared, so a per-place comment could only
    /// describe one place.
    private static let title = String(
        localized: "Restore Defaults",
        comment: """
            Puts the settings of the view it is in back to their shipped values. Appears on Tap \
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
        .disabled(isShipped)
        .confirmationDialog(question, isPresented: $confirming) {
            Button(role: .destructive) {
                restore()
            } label: {
                Text(Self.title)
            }
        } message: {
            message
        }
    }
}
