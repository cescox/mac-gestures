import AppKit

/// The app's on/off switch, in the window's titlebar and the status menu.
///
/// It writes the settings store but shows `Listening`'s state, never what was last clicked, so
/// either switch follows the other.
@MainActor
final class OnOffSwitch: NSSwitch {
    private let listening: Listening
    private let settingsStore: SettingsStore

    init(listening: Listening, settingsStore: SettingsStore) {
        self.listening = listening
        self.settingsStore = settingsStore
        super.init(frame: .zero)
        target = self
        action = #selector(toggle)
        // The name alone, as the status item's icon carries it: nothing to translate.
        setAccessibilityLabel(Bundle.main.name)

        // Lives as long as the switch: the menu stays open while its switch is used.
        onEveryChange(self) { control in
            control.state = control.listening.isOn ? .on : .off
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    @objc private func toggle(_ sender: NSSwitch) {
        settingsStore.settings.isOn = sender.state == .on
    }
}
