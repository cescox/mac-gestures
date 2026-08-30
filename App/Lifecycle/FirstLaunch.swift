import Foundation

/// Whether the app has ever run on this Mac: true exactly once, at the first launch. Stored in the
/// settings' domain, so uninstalling resets it.
enum FirstLaunch {
    private static let key = "hasLaunched"

    /// True the first time the app runs here, false ever after. It records that it ran, so asking
    /// twice cannot give two answers.
    static func isThis(_ defaults: UserDefaults) -> Bool {
        defer { defaults.set(true, forKey: key) }
        return !defaults.bool(forKey: key)
    }
}
