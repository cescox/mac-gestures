import Foundation

#if DEBUG

/// Hides everything a debug build has stored, so a UI test reads nothing a person left behind.
/// Hides rather than deletes: an argument-domain override outranks the persistent domain in every
/// read, so nothing on disk changes. The empty string hides a key, since every read then falls back
/// as on a fresh install. Values the launch already passed in are folded back in.
enum CleanLaunch {
    /// What the UI suite sets and a debug build looks for. An environment variable, not a
    /// preference, since Foundation parses launch arguments into the argument domain.
    static let variable = "CLEAN_LAUNCH"

    /// Hides every key `bundle`'s persistent domain holds, if the environment asked for it. Runs
    /// before anything reads a default or looks up a window frame.
    static func hideWhatIsStored(
        of bundle: String? = Bundle.main.bundleIdentifier,
        when environment: [String: String] = ProcessInfo.processInfo.environment,
        in defaults: UserDefaults = .standard
    ) {
        guard environment[variable] != nil, let bundle else { return }
        let stored = defaults.persistentDomain(forName: bundle) ?? [:]
        var shadow: [String: Any] = stored.mapValues { _ in "" }
        shadow.merge(defaults.volatileDomain(forName: UserDefaults.argumentDomain)) { _, asked in asked }
        defaults.setVolatileDomain(shadow, forName: UserDefaults.argumentDomain)
    }
}

#endif
