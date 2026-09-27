import AppKit
import Recognition
import Trackpads
import Recordings
import SwiftUI

/// General: what the app does, rather than what a tap is.
///
/// Only Debug Logging and Debug Recording are stored; the rest is the system's own fact, read
/// fresh each time the page is seen, so a copy cannot go stale.
struct GeneralPage: View {
    @Environment(SettingsStore.self) private var settingsStore
    /// Nil in a release build, and where Application Support cannot be reached; nil draws no row.
    @Environment(\.recording) private var recording
    /// Nil in a release build. Nil draws no row at all.
    @Environment(\.debugLog) private var debugLog

    /// The trackpad list, held here because a view with nothing to draw contributes nothing to a
    /// `Form`, so the cards could not hang their own first reading. SwiftUI may evaluate this
    /// default more than once; the extras are discarded.
    @State private var attached = AttachedTrackpads()

    /// How much disk the recording is taking. Read with the other system facts, and after a purge.
    @State private var bytes = 0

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

                debugSection
            }
        }
        .onAppearOrActivate {
            attached.read()
            bytes = recording?.bytes() ?? 0
        }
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

    /// The scaffolding, in a box of its own under a heading that says so. A release build has
    /// neither the log nor the recording, so this draws nothing, heading included. Its strings are
    /// `verbatim` literals, so none reaches the string catalog.
    @ViewBuilder private var debugSection: some View {
        if debugLog != nil || recording != nil {
            Form {
                Section {
                    debugLogging
                    recordingTouches
                } header: {
                    // A literal: the heading of scaffolding.
                    Text(verbatim: "Debug")
                }
            }
            .boxed()
            // Gives back the space `boxed()` takes: a grouped form still paints its background
            // there, over the trackpads' names.
            .scenePadding(.top)
        }
    }

    /// The logging switch, with where the lines land.
    @ViewBuilder private var debugLogging: some View {
        if debugLog != nil {
            VStack(alignment: .leading) {
                // Literals, like the rest of `debugSection`: no release build shows them.
                Toggle(isOn: Bindable(settingsStore).settings.isLogging) {
                    Text(verbatim: "Debug Logging")
                }
                Text(verbatim: "Writes what the app sees and decides to the system log, under \(DebugLog.subsystem).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var recordingTouches: some View {
        if let recording {
            VStack(alignment: .leading) {
                // Literals, like the rest of `debugSection`: no release build shows them.
                Toggle(isOn: Bindable(settingsStore).settings.isRecording) {
                    Text(verbatim: "Debug Recording")
                }
                Text(verbatim: """
                    Keeps what the trackpad reports and what \(Bundle.main.name) decides, for the last \
                    \(recording.retention.days) days, up to \(kept(recording.retention.bytes)). \
                    Tap ⌃⇧ to mark what just happened.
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
                            Text(verbatim: "Delete Recording")
                        }
                        Text(verbatim: "\(kept(bytes)) on disk")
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
}
