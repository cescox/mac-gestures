import AppKit
import SwiftUI

struct OpenTrackpadSettingsButton: View {
    var body: some View {
        Button(Self.title) {
            NSWorkspace.shared.open(SystemSettings.trackpad)
        }
    }

    private static let title = String(
        localized: "Open Trackpad Settings…",
        comment: """
            Button that opens System Settings at the Trackpad pane — on the sheet behind a gesture \
            page's note, and under the steps on onboarding's four-finger middle-click offer. The \
            ellipsis says another window follows.
            """)
}
