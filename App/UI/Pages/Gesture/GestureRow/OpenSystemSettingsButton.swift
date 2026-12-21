import AppKit
import SwiftUI

/// Opens System Settings where an option is changed.
///
/// Named for the window it arrives at, as System Settings titles it; a tab is not in the window's
/// title, so the steps beside the button name it.
struct OpenSystemSettingsButton: View {
    let location: SystemSettings.Location

    var body: some View {
        Button(Self.title(location)) {
            NSWorkspace.shared.open(location.url)
        }
    }

    private static func title(_ location: SystemSettings.Location) -> String {
        switch location {
        case .pointAndClick, .moreGestures:
            String(
                localized: "Open Trackpad Settings…",
                comment: """
                    Button that opens System Settings at the Trackpad pane, on the sheet behind a \
                    gesture page's note. The ellipsis says another window follows.
                    """)
        case .pointerControl:
            String(
                localized: "Open Pointer Control Settings…",
                comment: """
                    Button that opens System Settings at Accessibility's Pointer Control — on the \
                    sheet behind the note on the Three Fingers page's Click and swipe rows while \
                    Three Finger Drag is on. "Pointer Control" is the page's title, which must match \
                    System Settings › Accessibility in this language. The ellipsis says another \
                    window follows.
                    """)
        case .zoom:
            String(
                localized: "Open Zoom Settings…",
                comment: """
                    Button that opens System Settings at Accessibility's Zoom, on the sheet behind \
                    the ⚠︎ on a Middle Drag row while Zoom's scroll gesture is on. "Zoom" is the \
                    page's title, which must match System Settings › Accessibility in this \
                    language. The ellipsis says another window follows.
                    """)
        }
    }
}
