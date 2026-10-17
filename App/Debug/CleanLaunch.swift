import Foundation

#if DEBUG

/// Hides everything a debug build has stored, so a UI test reads nothing a person left behind.
///
/// Hides rather than deletes, since the persistent domain may be the developer's own: an
/// argument-domain override outranks the stored domain in every read, including AppKit's window
/// frame, and touches nothing on disk. The empty string is what hides a key, because every read the
/// app makes fails on it and falls back as a fresh install does. Values the launch already put in
/// the argument domain are folded back in after, so a test can still switch something off.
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
