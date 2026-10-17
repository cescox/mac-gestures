import SwiftUI
import Trackpads

/// General: what the app does, rather than what a tap is.
///
/// Only Debug Logging and Debug Recording are stored; the rest is the system's own fact, read
/// fresh each time the page is seen, so a copy cannot go stale.
struct GeneralPage: View {
    /// The trackpad list, held here because a view with nothing to draw contributes nothing to a
    /// `Form`, so the cards could not hang their own first reading. SwiftUI may evaluate this
    /// default more than once; the extras are discarded.
    @State private var attached = AttachedTrackpads()

    var body: some View {
        // Nothing pinned: this page demonstrates nothing, so all of it scrolls.
        PageLayout {
            VStack(alignment: .leading, spacing: 0) {
                Form {
                    Section {
                        OpenAtLoginSwitch()
                    }
                }
                .boxed()

                trackpads

                DebugBox()
            }
        }
        .onAppearOrActivate { attached.read() }
    }

    /// The trackpads attached, under a heading of their own and outside the form: nothing in it can
    /// be done, and a grouped background around it would offer a control that is not there.
    private var trackpads: some View {
        // One title for the heading and for the group's VoiceOver name.
        let title = String(
            localized: "Trackpads",
            comment: "Heading of General's group listing the trackpads attached right now."
        )

        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                // In by as much as a grouped form insets its section headings, so it lines up with
                // the other headings of a group in the window. No API reports it.
                .padding(.leading, 10)

            TrackpadCards(attached: attached.trackpads)
                // A container, not an element: as an element the grid has no description, which the
                // audit flags.
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
        }
        // The system's own padding lands on the line the box draws, with no figure to go stale.
        .scenePadding([.horizontal, .top])
    }
}
