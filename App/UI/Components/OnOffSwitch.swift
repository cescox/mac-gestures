import AppKit

/// The app's on/off switch, in the window's titlebar and the status menu.
///
/// It reads and writes the store only, and shows the stored value rather than what was last
/// clicked, so either switch follows the other.
@MainActor
final class OnOffSwitch: NSSwitch {
    private let settingsStore: SettingsStore

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
        super.init(frame: .zero)
        target = self
        action = #selector(toggle)
        // The name alone, as the status item's icon carries it: nothing to translate.
        setAccessibilityLabel(Bundle.main.name)

        // Lives as long as the switch: the menu stays open while its switch is used.
        onEveryChange(self) { control in
            control.state = control.settingsStore.settings.isOn ? .on : .off
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    @objc private func toggle(_ sender: NSSwitch) {
        settingsStore.settings.isOn = sender.state == .on
    }
}
