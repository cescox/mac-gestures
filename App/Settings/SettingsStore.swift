import Foundation
import Observation
import struct Recognition.Millimetres

/// The app's one live `Settings`: General and Tuning both read and write it and nothing else. It
/// stores and names nobody who holds a value; whoever acts on a setting watches it, as `Assembly`
/// routes each one.
///
/// A key per value, not one encoded blob: a key apiece is legible to `defaults read`, and a value
/// nobody set, or one added later, arrives defaulted without invalidating the rest. Nothing is
/// debounced: writes land in memory and the system owns when they reach disk, so deferring them
/// would only open a window where a change made and then quit is lost.
@MainActor
@Observable
final class SettingsStore {
    private let defaults: UserDefaults

    /// Bound directly by General and Tuning: every write lands here first.
    var settings: Settings {
        didSet {
            // A `Binding` can reassign the whole struct with nothing changed; this stops it storing
            // anything.
            guard settings != oldValue else { return }
            store(settings, changedFrom: oldValue)
        }
    }

    /// Starts from what is stored, and writes none of it back.
    init(defaults: UserDefaults) {
        self.defaults = defaults
        self.settings = Self.load(from: defaults)
    }

    /// A value never set, or not a number, reads as its default.
    private static func load(from defaults: UserDefaults) -> Settings {
        var settings = Settings()
        for field in fields { field.load(from: defaults, into: &settings) }
        return settings
    }

    /// Only the keys whose values moved, so a UI test toggling one switch cannot carry the others
    /// back over what a person had set.
    private func store(_ settings: Settings, changedFrom old: Settings) {
        for field in Self.fields { field.store(settings, changedFrom: old, in: defaults) }
    }

    // MARK: - The stored fields

    /// Every stored value, once: the name a person sees in `defaults read`, and where the value
    /// sits in `Settings`. Loading and storing both walk this, so a value cannot be loaded and
    /// never saved. A setting renamed or given a new meaning gets a new key and the old one is
    /// dropped, never migrated: a tuned value carried to a rule that judges differently is a number
    /// nobody can defend.
    private static let fields: [Field] = [
        Field("togetherInterval", .number(\.recognition.togetherInterval)),
        Field("tapWindow", .number(\.recognition.tapWindow)),
        Field("drift", .length(\.recognition.drift)),
        Field("isMultiTapOn", .flag(\.recognition.isMultiTapOn)),
        Field("multiTapInterval", .number(\.recognition.multiTapInterval)),
        Field("isPalmGuardOn", .flag(\.recognition.isPalmGuardOn)),
        Field("palmGuardWidth", .length(\.recognition.palmGuardWidth)),
        Field("isOn", .flag(\.isOn)),
        Field("isLogging", .flag(\.isLogging)),
        Field("isRecording", .flag(\.isRecording)),
    ]

    /// One stored value: its key, and where in `Settings` it is read from and written to.
    private struct Field {
        let key: String
        let place: Place

        init(_ key: String, _ place: Place) {
            self.key = key
            self.place = place
        }

        /// Where the value sits, by what it holds: every number is stored bare in the preferences.
        enum Place {
            case number(WritableKeyPath<Settings, Double>)
            case length(WritableKeyPath<Settings, Millimetres>)
            case flag(WritableKeyPath<Settings, Bool>)
        }

        /// The stored value into `settings`, where one of the right kind is stored.
        func load(from defaults: UserDefaults, into settings: inout Settings) {
            switch place {
            case let .number(path):
                if let value = Self.number(key, in: defaults) { settings[keyPath: path] = value }
            case let .length(path):
                if let value = Self.number(key, in: defaults) { settings[keyPath: path] = .init(value) }
            case let .flag(path):
                if let value = defaults.object(forKey: key) as? Bool { settings[keyPath: path] = value }
            }
        }

        /// The value written under its key, where it moved.
        func store(_ settings: Settings, changedFrom old: Settings, in defaults: UserDefaults) {
            switch place {
            case let .number(path): write(settings[keyPath: path], old[keyPath: path], in: defaults)
            case let .length(path): write(settings[keyPath: path].value, old[keyPath: path].value, in: defaults)
            case let .flag(path): write(settings[keyPath: path], old[keyPath: path], in: defaults)
            }
        }

        private func write<Value: Equatable>(_ value: Value, _ old: Value, in defaults: UserDefaults) {
            guard value != old else { return }
            defaults.set(value, forKey: key)
        }

        /// Never `double(forKey:)`: it returns 0 for a key nobody set, and a threshold reading as 0
        /// rather than as its default is a recogniser that refuses everything.
        private static func number(_ key: String, in defaults: UserDefaults) -> Double? {
            (defaults.object(forKey: key) as? NSNumber)?.doubleValue
        }
    }
}
