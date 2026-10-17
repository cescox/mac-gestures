import AppKit
import Recordings
import SwiftUI

/// General's debug section: scaffolding that a release build does not show, heading included. Its
/// strings are `verbatim` literals: a bare string given to `Text`, `Toggle` or `Button` is
/// extracted into the string catalog, and no translator should see a build nobody ships.
struct DebugBox: View {
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(\.debugTools) private var debugTools

    /// Disk taken by the recording, read whenever the page is seen and after a purge.
    @State private var bytes = 0

    var body: some View {
        if let debugTools {
            Form {
                Section {
                    debugLogging
                    if let recording = debugTools.recording {
                        recordingTouches(recording)
                    }
                } header: {
                    // A literal: the heading of scaffolding.
                    Text(verbatim: "Debug")
                }
            }
            .boxed()
            // Gives back the space `boxed()` takes: a grouped form still paints its background
            // there, over the trackpads' names.
            .scenePadding(.top)
            .onAppearOrActivate {
                bytes = debugTools.recording?.bytes() ?? 0
            }
        }
    }

    /// The logging switch, with where the lines land.
    private var debugLogging: some View {
        VStack(alignment: .leading) {
            Toggle(isOn: Bindable(settingsStore).settings.isLogging) {
                Text(verbatim: "Debug Logging")
            }
            Text(verbatim: "Writes what the app sees and decides to the system log, under \(DebugLog.subsystem).")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The recording switch, its cost and how to delete it; absent when there is nowhere to write.
    private func recordingTouches(_ recording: Recording) -> some View {
        VStack(alignment: .leading) {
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
                    // The way in: a sandbox container path is not something a person can type.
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

    /// Disk as the system writes it, as Finder and Storage do.
    private func kept(_ count: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
    }
}
