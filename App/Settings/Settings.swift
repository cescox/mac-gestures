import Recognition

/// Everything a person has chosen, as one value so everything reading a setting reads the same
/// copy. Launch at Login is not a field: `SMAppService` owns it, and a copy could only go stale.
struct Settings: Equatable, Sendable {
    var thresholds = Thresholds()
    var isOn = true

    /// On while the app is being built, off before it ships: a release must not write every contact
    /// to the system log by default.
    var isLogging = true

    /// Whether the app keeps every reading the trackpad delivers. Off, because it writes to disk
    /// continuously. Stored in release builds too, so no `#if` runs through `SettingsStore`.
    var isRecording = false
}
