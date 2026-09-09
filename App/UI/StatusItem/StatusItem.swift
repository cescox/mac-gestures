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
    private let permission: AccessibilityPermission
    /// Held because a menu does not keep its own delegate alive, and this menu is its own.
    private let menu: StatusMenu

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(
        listening: Listening,
        permission: AccessibilityPermission,
        settingsStore: SettingsStore,
        recording: Recording.Writer?,
        summary: StatusMenuDebug?,
        showSettings: @escaping @MainActor () -> Void,
        allowAccessibility: @escaping @MainActor () -> Void
    ) {
        self.listening = listening
        self.permission = permission
        menu = StatusMenu(
            listening: listening,
            permission: permission,
            settingsStore: settingsStore,
            recording: recording,
            summary: summary,
            showSettings: showSettings,
            allowAccessibility: allowAccessibility
        )
        item.menu = menu

        // Redrawn for as long as this item exists; it is what shows while the menu is closed.
        onEveryChange(self) { statusItem in
            // The mark and the words together: one without the other reports trouble to half its
            // readers.
            let image = StatusIcon.image(for: statusItem.situation)
            image.accessibilityDescription = StatusIcon.spoken(
                isOn: statusItem.listening.isOn, isTrusted: statusItem.permission.isTrusted)
            statusItem.item.button?.image = image
        }
    }

    private var situation: StatusIcon.Situation {
        StatusIcon.situation(isOn: listening.isOn, isTrusted: permission.isTrusted)
    }
}
