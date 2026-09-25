import Foundation
import Observation
import struct Recognition.Thresholds

/// The app's one live `Settings`: General and Tuning both read and write it and nothing else. A key
/// per value, not one encoded blob: a value nobody set, or added later, arrives defaulted without
/// invalidating the rest. Nothing is debounced: writes land in memory, and deferring them would
/// only open a window where a change made and then quit is lost.
@MainActor
@Observable
final class SettingsStore {
    /// The names a person sees in `defaults read`. A setting that changes meaning gets a new key
    /// and the old one is dropped, never migrated: a tuned value carried to a rule that judges
    /// differently is a number nobody can defend.
    private enum Key {
        static let togetherInterval = "togetherInterval"
        static let tapWindow = "tapWindow"
        static let drift = "drift"
        static let isMultiTapOn = "isMultiTapOn"
        static let multiTapInterval = "multiTapInterval"
        static let isPalmGuardOn = "isPalmGuardOn"
        static let palmGuardWidth = "palmGuardWidth"
        static let isOn = "isOn"
        static let isLogging = "isLogging"
        static let isRecording = "isRecording"
    }

    private let defaults: UserDefaults
    private let pushThresholds: (Thresholds) -> Void
    /// Told when the Multiple taps switch moves, which decides whether a deeper-tap binding runs.
    /// The engine hears it inside the thresholds; the bindings hear it alone.
    private let pushMultiTap: (Bool) -> Void
    /// Told when `isOn` moves, which starts and stops the sensor. Both switches write only this
    /// store, so neither has to know about `Listening`.
    private let pushOn: (Bool) -> Void
    private let pushLogging: (Bool) -> Void
    private let pushRecording: (Bool) -> Void

    /// Bound directly by General and Tuning: every write lands here first.
    var settings: Settings {
        didSet {
            // A `Binding` can reassign the whole struct with nothing changed; this stops it storing
            // anything.
            guard settings != oldValue else { return }
            store(settings, changedFrom: oldValue)
            if settings.thresholds != oldValue.thresholds {
                pushThresholds(settings.thresholds)
            }
            if settings.thresholds.isMultiTapOn != oldValue.thresholds.isMultiTapOn {
                pushMultiTap(settings.thresholds.isMultiTapOn)
            }
            if settings.isOn != oldValue.isOn {
                pushOn(settings.isOn)
            }
            if settings.isLogging != oldValue.isLogging {
                pushLogging(settings.isLogging)
            }
            if settings.isRecording != oldValue.isRecording {
                pushRecording(settings.isRecording)
            }
        }
    }

    /// `loaded` is read before this exists: the app needs the thresholds to build the monitor this
    /// will push into.
    init(
        defaults: UserDefaults,
        loaded: Settings,
        pushThresholds: @escaping (Thresholds) -> Void,
        pushMultiTap: @escaping (Bool) -> Void,
        pushOn: @escaping (Bool) -> Void,
        pushLogging: @escaping (Bool) -> Void,
        pushRecording: @escaping (Bool) -> Void
    ) {
        self.defaults = defaults
        self.pushThresholds = pushThresholds
        self.pushMultiTap = pushMultiTap
        self.pushOn = pushOn
        self.pushLogging = pushLogging
        self.pushRecording = pushRecording
        self.settings = loaded
    }

    /// A value never set, or not a number, reads as its default.
    static func load(from defaults: UserDefaults) -> Settings {
        var settings = Settings()
        if let value = number(Key.togetherInterval, in: defaults) {
            settings.thresholds.togetherInterval = value
        }
        if let value = number(Key.tapWindow, in: defaults) { settings.thresholds.tapWindow = value }
        if let value = number(Key.drift, in: defaults) { settings.thresholds.drift = .init(value) }
        if let value = defaults.object(forKey: Key.isMultiTapOn) as? Bool {
            settings.thresholds.isMultiTapOn = value
        }
        if let value = number(Key.multiTapInterval, in: defaults) {
            settings.thresholds.multiTapInterval = value
        }
        if let value = defaults.object(forKey: Key.isPalmGuardOn) as? Bool {
            settings.thresholds.isPalmGuardOn = value
        }
        if let value = number(Key.palmGuardWidth, in: defaults) {
            settings.thresholds.palmGuardWidth = .init(value)
        }
        if let value = defaults.object(forKey: Key.isOn) as? Bool { settings.isOn = value }
        if let value = defaults.object(forKey: Key.isLogging) as? Bool { settings.isLogging = value }
        if let value = defaults.object(forKey: Key.isRecording) as? Bool {
            settings.isRecording = value
        }
        return settings
    }

    /// Never `double(forKey:)`: it returns 0 for a key nobody set, and a threshold reading as 0
    /// rather than as its default is a recogniser that refuses everything.
    private static func number(_ key: String, in defaults: UserDefaults) -> Double? {
        (defaults.object(forKey: key) as? NSNumber)?.doubleValue
    }

    /// Only the keys whose values moved, so a UI test toggling one switch cannot carry the others
    /// back over what a person had set.
    private func store(_ settings: Settings, changedFrom old: Settings) {
        writeIfChanged(
            settings.thresholds.togetherInterval, old.thresholds.togetherInterval,
            forKey: Key.togetherInterval)
        writeIfChanged(
            settings.thresholds.tapWindow, old.thresholds.tapWindow, forKey: Key.tapWindow)
        writeIfChanged(
            settings.thresholds.drift.value, old.thresholds.drift.value,
            forKey: Key.drift)
        writeIfChanged(
            settings.thresholds.isMultiTapOn, old.thresholds.isMultiTapOn, forKey: Key.isMultiTapOn)
        writeIfChanged(
            settings.thresholds.multiTapInterval, old.thresholds.multiTapInterval,
            forKey: Key.multiTapInterval)
        writeIfChanged(
            settings.thresholds.isPalmGuardOn, old.thresholds.isPalmGuardOn,
            forKey: Key.isPalmGuardOn)
        writeIfChanged(
            settings.thresholds.palmGuardWidth.value, old.thresholds.palmGuardWidth.value,
            forKey: Key.palmGuardWidth)
        writeIfChanged(settings.isOn, old.isOn, forKey: Key.isOn)
        writeIfChanged(settings.isLogging, old.isLogging, forKey: Key.isLogging)
        writeIfChanged(settings.isRecording, old.isRecording, forKey: Key.isRecording)
    }

    private func writeIfChanged<Value: Equatable>(_ value: Value, _ old: Value, forKey key: String) {
        guard value != old else { return }
        defaults.set(value, forKey: key)
    }
}
