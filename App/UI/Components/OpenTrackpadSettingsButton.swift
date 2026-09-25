import AppKit
import SwiftUI

struct OpenTrackpadSettingsButton: View {
    var body: some View {
        Button(SystemGesture.openTrackpadSettings) {
            NSWorkspace.shared.open(SystemGesture.trackpadSettings)
        }
    }
}
