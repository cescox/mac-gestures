import Foundation
import Observation
import struct Recognition.Gesture

/// Which of the app's gestures macOS is acting on right now: `owner(of:)` answers which option has
/// a gesture, or nil. Values are read at construction and whenever their domain is written, so
/// turning an option off in System Settings frees the gesture with no relaunch.
@MainActor
@Observable
final class SystemOptions {
    private let entries: [SystemOption]
    /// What each watched trackpad key holds, where a number or a bool; absent otherwise.
    private var values: [String: SystemOption.Value] = [:]
    /// What each watched Dock switch holds, where a bool; absent reads as the Mac's default.
    private var switches: [String: Bool] = [:]

    @ObservationIgnored private let trackpad: UserDefaults
    @ObservationIgnored private let dock: UserDefaults
    @ObservationIgnored private var watches: [DefaultsWatch] = []

    init(
        entries: [SystemOption] = SystemOption.allCases,
        trackpad: String = "com.apple.AppleMultitouchTrackpad",
        dock: String = "com.apple.dock"
    ) {
        self.entries = entries
        self.trackpad = UserDefaults(suiteName: trackpad)!
        self.dock = UserDefaults(suiteName: dock)!
        let keys = Array(Set(entries.map(\.key)))
        let switchKeys = Array(Set(entries.compactMap(\.dockSwitch?.key)))
        // Watches before reading: a write landing between the two would be in neither.
        watches = [
            DefaultsWatch(self.trackpad, keys: keys) { [weak self] in self?.readValues(keys) },
            DefaultsWatch(self.dock, keys: switchKeys) { [weak self] in self?.readSwitches(switchKeys) },
        ]
        readValues(keys)
        readSwitches(switchKeys)
    }

    func owner(of gesture: Gesture) -> SystemOption? {
        entries.first { isOn($0) && $0.takes(gesture) }
    }

    func isOn(_ option: SystemOption) -> Bool {
        guard values[option.key] == option.onValue else { return false }
        guard let dockSwitch = option.dockSwitch else { return true }
        return switches[dockSwitch.key] ?? dockSwitch.isOnWhenUnwritten
    }

    /// Every option to change so macOS lets go of the gesture: those on that take it, and any on
    /// that the pane moves with one of them. Each row of System Settings once, though under the
    /// three-finger choice its four-finger key is on too.
    func options(freeing gesture: Gesture) -> [SystemOption] {
        let owners = entries.filter { isOn($0) && $0.takes(gesture) }
        var rows = Set<SystemOption>()
        return entries.filter { option in
            isOn(option) && owners.contains { $0 == option || $0.sharesChoice(with: option) }
        }
        .filter { rows.insert($0.row).inserted }
    }

    /// A suite answers an unheld key from the global domain too; an entry's key must never collide
    /// with a global one.
    private func readValues(_ keys: [String]) {
        values = Dictionary(uniqueKeysWithValues: keys.compactMap { key in
            Self.value(trackpad.object(forKey: key)).map { (key, $0) }
        })
    }

    private func readSwitches(_ keys: [String]) {
        switches = Dictionary(uniqueKeysWithValues: keys.compactMap { key in
            guard case let .bool(isOn)? = Self.value(dock.object(forKey: key)) else { return nil }
            return (key, isOn)
        })
    }

    /// A bool is stored as a number, so the stored type tells them apart.
    private static func value(_ stored: Any?) -> SystemOption.Value? {
        guard let number = stored as? NSNumber else { return nil }
        return CFGetTypeID(number) == CFBooleanGetTypeID()
            ? .bool(number.boolValue) : .number(number.intValue)
    }
}
