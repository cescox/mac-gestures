import AppKit
import Recognition
import Recordings
import Trackpads

/// The app's place in the menu bar: the button, what it wears, and the menu behind it. The menu
/// is written afresh each time it opens; the button has no such moment, so it is redrawn for as
/// long as the app runs.
@MainActor
final class StatusItem {
    private let listening: Listening
    /// Held because a menu does not keep its own delegate alive, and this menu is its own.
    private let menu: StatusMenu

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(
        listening: Listening,
        permission: AccessibilityPermission,
        settingsStore: SettingsStore,
        recording: Recording.Writer?,
        summary: StatusMenuDebug?,
        showSettings: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        menu = StatusMenu(
            listening: listening,
            permission: permission,
            settingsStore: settingsStore,
            recording: recording,
            summary: summary,
            showSettings: showSettings
        )
        item.menu = menu

        // Redrawn for as long as this item exists; it is what shows while the menu is closed.
        onEveryChange(self) { statusItem in
            // The mark and the words together: one without the other reports trouble to half its
            // readers.
            let state = statusItem.listening.state
            let image = StatusIcon.image(for: state)
            image.accessibilityDescription = StatusIcon.spoken(for: state)
            statusItem.item.button?.image = image
        }
    }
}
