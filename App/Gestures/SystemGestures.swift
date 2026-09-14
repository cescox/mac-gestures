import Foundation
import Observation
import struct Recognition.Gesture

/// Which of the app's gestures macOS is acting on right now: which option owns a gesture, or nil.
/// Read from the setting System Settings writes and observed through the same `UserDefaults`, so
/// what is watched and what is read cannot come apart. `owner(of:)` is a lookup, never a read:
/// it runs for every gesture emitted and on every page redraw.
@MainActor
@Observable
final class SystemGestures {
    /// The preference domain System Settings writes the built-in trackpad's options to.
    static let builtInTrackpadDomain = "com.apple.AppleMultitouchTrackpad"

    private let entries: [SystemGesture]
    /// Absent for a key that is unset or holds anything else, so only an entry's own on-value
    /// matches.
    private var values: [String: Int] = [:]

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var watch: Watch?

    init(entries: [SystemGesture] = SystemGesture.all, domain: String) {
        self.entries = entries
        defaults = UserDefaults(suiteName: domain)!
        let keys = Array(Set(entries.map(\.key)))
        // Watches before reading: a write landing between the two would be in neither.
        watch = Watch(defaults, keys: keys) { [weak self] in self?.read(keys) }
        read(keys)
    }

    func owner(of gesture: Gesture) -> SystemGesture? {
        entries.first { values[$0.key] == $0.onValue && $0.takes(gesture) }
    }

    /// A suite answers an unheld key from the global domain too; an entry's key must never collide
    /// with a global one.
    private func read(_ keys: [String]) {
        values = Dictionary(uniqueKeysWithValues: keys.compactMap { key in
            Self.number(defaults.object(forKey: key)).map { (key, $0) }
        })
    }

    /// A number, and only a number: a stored bool would otherwise read as 1.
    private static func number(_ stored: Any?) -> Int? {
        guard let number = stored as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return nil
        }
        return number.intValue
    }

    /// An `NSObject`, the only shape key-value observation registers on. Told on any thread, so the
    /// answer is hopped to the main actor, which keeps `values` there.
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
