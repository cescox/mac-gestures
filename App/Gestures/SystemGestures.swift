import Foundation
import Observation
import enum Recognition.Gesture

/// Which of the app's gestures macOS is acting on right now: which option owns a gesture, or nil.
/// Read from the setting System Settings writes and observed through the same `UserDefaults`, so
/// what is watched and what is read cannot come apart. `owner(of:)` is a lookup, never a read:
/// it runs for every gesture emitted and on every page redraw.
@MainActor
@Observable
final class SystemGestures {
    /// The preference domain System Settings writes the built-in trackpad's options to.
    static let builtInTrackpadDomain = "com.apple.AppleMultitouchTrackpad"
    static let dockDomain = "com.apple.dock"

    private let entries: [SystemGesture]
    /// Absent for a key that is unset or holds anything else, so only an entry's own on-value
    /// matches.
    private var values: [String: Int] = [:]
    /// What each watched Dock switch holds, where a bool; absent reads as the Mac's default.
    private var switches: [String: Bool] = [:]

    @ObservationIgnored private let trackpad: UserDefaults
    @ObservationIgnored private let dock: UserDefaults
    @ObservationIgnored private var watches: [Watch] = []

    init(entries: [SystemGesture] = SystemGesture.allCases, trackpad: String, dock: String) {
        self.entries = entries
        self.trackpad = UserDefaults(suiteName: trackpad)!
        self.dock = UserDefaults(suiteName: dock)!
        let keys = Array(Set(entries.map(\.key)))
        let switchKeys = Array(Set(entries.compactMap(\.dockSwitch?.key)))
        // Watches before reading: a write landing between the two would be in neither.
        watches = [
            Watch(self.trackpad, keys: keys) { [weak self] in self?.readValues(keys) },
            Watch(self.dock, keys: switchKeys) { [weak self] in self?.readSwitches(switchKeys) },
        ]
        readValues(keys)
        readSwitches(switchKeys)
    }

    func owner(of gesture: Gesture) -> SystemGesture? {
        entries.first { isOn($0) && $0.takes(gesture) }
    }

    func isOn(_ option: SystemGesture) -> Bool {
        guard values[option.key] == option.onValue else { return false }
        guard let dockSwitch = option.dockSwitch else { return true }
        return switches[dockSwitch.key] ?? dockSwitch.isOnWhenUnwritten
    }

    /// The other option on the same key and on-value that is on too, or nil.
    func partner(of option: SystemGesture) -> SystemGesture? {
        entries.first {
            $0 != option && $0.key == option.key && $0.onValue == option.onValue && isOn($0)
        }
    }

    /// A suite answers an unheld key from the global domain too; an entry's key must never collide
    /// with a global one.
    private func readValues(_ keys: [String]) {
        values = Dictionary(uniqueKeysWithValues: keys.compactMap { key in
            Self.number(trackpad.object(forKey: key)).map { (key, $0) }
        })
    }

    private func readSwitches(_ keys: [String]) {
        switches = Dictionary(uniqueKeysWithValues: keys.compactMap { key in
            Self.flag(dock.object(forKey: key)).map { (key, $0) }
        })
    }

    /// A number, and only a number: a stored bool would otherwise read as 1.
    private static func number(_ stored: Any?) -> Int? {
        guard let number = stored as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return nil
        }
        return number.intValue
    }

    /// A bool, and only a bool: anything else reads as unwritten, and so as the default.
    private static func flag(_ stored: Any?) -> Bool? {
        guard let number = stored as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }

    /// Told on whatever thread the write happened, so hopped to the main actor.
    private final class Watch: NSObject {
        private let defaults: UserDefaults
        private let keys: [String]
        private let changed: @Sendable @MainActor () -> Void

        init(
            _ defaults: UserDefaults, keys: [String],
            changed: @escaping @Sendable @MainActor () -> Void
        ) {
            self.defaults = defaults
            self.keys = keys
            self.changed = changed
            super.init()
            for key in keys {
                defaults.addObserver(self, forKeyPath: key, options: [], context: nil)
            }
        }

        deinit {
            for key in keys { defaults.removeObserver(self, forKeyPath: key) }
        }

        override func observeValue(
            forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
            context: UnsafeMutableRawPointer?
        ) {
            let changed = changed
            Task { @MainActor in changed() }
        }
    }
}
