import Foundation

/// Calls `changed` whenever any of `keys` is written in `defaults`, by this process or by System
/// Settings. Told on whatever thread the write happened, so hopped to the main actor.
final class DefaultsWatch: NSObject {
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
