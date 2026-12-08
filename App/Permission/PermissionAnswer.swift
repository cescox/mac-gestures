import ApplicationServices

/// What macOS says about the permission, in the app and in `PermissionTool`, whose exit status is
/// the raw value.
enum PermissionAnswer: Int32 {
    case allowed = 0
    case missing = 1
    /// From macOS 27.3: allowed to control only the apps the person chose. A click or key posted
    /// to no app in particular, as the app posts them, is then dropped without a word.
    case chosenAppsOnly = 2

    /// macOS's answer, honest only in a process that has just started.
    static func read() -> PermissionAnswer {
        guard AXIsProcessTrusted() else { return .missing }
        guard #available(macOS 27.3, *) else { return .allowed }
        // Spelled out: older SDKs lack the constants. True only when every app is covered.
        let everyApp = ["AXTrustedCheckOptionTargetBundleIdentifier": "*"] as CFDictionary
        return AXIsProcessTrustedWithOptions(everyApp) ? .allowed : .chosenAppsOnly
    }
}
