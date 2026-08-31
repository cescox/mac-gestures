import AppKit
import Recognition
import Trackpads
import Recordings
import SwiftUI

/// General: what the app does, rather than what a tap is.

/// Only Debug Logging and Debug Recording are stored; the rest is the system's own fact, read fresh
/// each time the page is seen, so a copy cannot go stale.
struct GeneralPage: View {
    @Bindable var settingsStore: SettingsStore
    /// Nil in a release build, and where Application Support cannot be reached; nil draws no row.
    let recording: Recording.Writer?

    /// Read fresh on appearing, whenever the app comes forward, and after every toggle: Login Items
    /// can change it while the app is not running, and a registration can fail.
    @State private var isRegistered = LoginItem.isRegistered

    /// The trackpad list, held here because a view with nothing to draw contributes nothing to a
    /// `Form`, so the cards could not hang their own first reading. SwiftUI may evaluate this
    /// default more than once; the extras are discarded.
    @State private var attached = AttachedTrackpads()

    /// How much disk the recording is taking. Read with the other system facts, and after a purge.
    @State private var bytes = 0

    var body: some View {
        // Zero: the form carries its own inset below the box, and a stack spacing would add to it.
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    Toggle(
                        String(
                            localized: "Launch at Login",
                            comment: "General's toggle: start %@ automatically when you log in."
                        ),
                        isOn: launchAtLogin
                    )
                    debugLogging
                    recordingTouches
                }
            }
            .formStyle(.grouped)
            // Fixed to its content, or the form's scroller takes the whole pane.
            .fixedSize(horizontal: false, vertical: true)

            trackpads
        }
        .onAppearOrActivate {
            isRegistered = LoginItem.isRegistered
            attached.read()
            bytes = recording?.bytes() ?? 0
        }
    }

    /// The trackpads attached, under a heading of their own and outside the form: nothing in it can
    /// be done, and a grouped background around it would offer a control that is not there.
    private var trackpads: some View {
        // One title for the heading and for the group's VoiceOver name.
        let heading = String(
            localized: "Trackpads",
            comment: "Heading of General's group listing the trackpads attached right now."
        )

        return VStack(alignment: .leading, spacing: 8) {
            Text(heading).font(.headline)

            TrackpadCards(attached: Trackpad.inListOrder(attached.trackpads))
                // A container, not an element: as an element the grid has no description, which the
                // audit flags.
                .accessibilityElement(children: .contain)
                .accessibilityLabel(heading)
        }
        // The system's own padding lands on the line the box draws, with no figure to go stale.
        .scenePadding(.horizontal)
    }

    /// The logging switch, with where the lines land.
    private var debugLogging: some View {
        VStack(alignment: .leading) {
            Toggle(
                String(
                    localized: "Debug Logging",
                    comment: "General's toggle: whether %@ records what it sees in the system log."
                ),
                isOn: $settingsStore.settings.isLogging
            )
            Text(
                "Records what \(Bundle.main.name) sees in the system log. Open Console and search for \(Bundle.main.name) to read it.",
                comment: """
                    The line under General's Debug Logging toggle. Console is the macOS app that \
                    reads the system log, and keeps its name in every language. %@ is the app's name.
                    """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The recording switch, what it costs, and the way to be rid of it. Scaffolding: a nil
    /// recording draws nothing, and its strings are `verbatim` literals so none reaches the string
    /// catalog.
    @ViewBuilder private var recordingTouches: some View {
        if let recording {
            VStack(alignment: .leading) {
                Toggle(isOn: $settingsStore.settings.isRecording) {
                    Text(verbatim: "Debug Recording")
                }
                Text(verbatim: """
                    Writes everything the trackpad reports, and every tap \(Bundle.main.name) accepts or \
                    refuses, so a tap that went wrong can be read afterwards. Kept for \
                    \(recording.retention.days) days or \(kept(recording.retention.bytes)), whichever \
                    comes first. While it is on, the menu bar offers Mark This in the Recording — \
                    for the moment when nothing was recognised at all, which leaves no other \
                    trace in the file.
                    """)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if settingsStore.settings.isRecording || bytes > 0 {
                    HStack {
                        // The way in: the alternative is a sandbox container path nobody can type.
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([recording.directory])
                        } label: {
                            Text(verbatim: "Show in Finder")
                        }
                        Button {
                            recording.purge()
                            bytes = 0
                        } label: {
                            Text(verbatim: "Delete")
                        }
                        Text(verbatim: "keeping \(kept(bytes))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    /// Disk as the system writes it, as Finder and Storage do.
    private func kept(_ count: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { isRegistered },
            // `LoginItem` answers with what the system says afterwards, never what was asked for.
            set: { isRegistered = LoginItem.setRegistered($0) }
        )
    }
}
