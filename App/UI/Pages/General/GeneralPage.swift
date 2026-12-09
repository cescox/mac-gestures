import SwiftUI
import Trackpads

/// General: what the app does, rather than what a tap is.
///
/// Only Debug Logging and Debug Recording are in the app's settings. Update Automatically is the
/// updater's to store, and the rest is the system's own fact, read fresh each time the page is
/// seen, so a copy cannot go stale.
struct GeneralPage: View {
    @Environment(Updates.self) private var updates

    /// The trackpad list, held here because a view with nothing to draw contributes nothing to a
    /// `Form`, so the cards could not hang their own first reading. SwiftUI may evaluate this
    /// default more than once; the extras are discarded.
    @State private var attached = AttachedTrackpads()

    var body: some View {
        // Nothing pinned: this page demonstrates nothing, so all of it scrolls.
        PageLayout {
            Section {
                OpenAtLoginSwitch()
                UpdateAutomaticallySwitch(isOn: Bindable(updates).isAutomatic)
            }
            trackpads
            DebugBox()
        }
        .onAppearOrActivate { attached.read() }
    }

    /// The attached trackpads, last of what ships because nothing in it can be done.
    private var trackpads: some View {
        // One title for the heading and for the group's VoiceOver name.
        let title = String(
            localized: "Trackpads",
            comment: "Heading of General's group listing the trackpads attached right now."
        )

        // In the footer: a grouped form boxes every row and ignores `listRowBackground`. The
        // footer's smaller grey type is set back to a row's.
        return Section {
        } header: {
            Text(title)
        } footer: {
            TrackpadCards(attached: attached.trackpads)
                .font(.body)
                .foregroundStyle(.primary)
                // A container, not an element: as an element the grid has no description, which the
                // audit flags.
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
        }
    }
}
