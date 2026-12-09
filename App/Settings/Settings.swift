/// Everything a person has chosen, as one value so everything reading a setting reads the same
/// copy. Open at Login is not a field: `SMAppService` owns it, and a copy could only go stale.
/// Nor is Update Automatically, which the updater stores.
struct Settings: Equatable, Sendable {
    var recognition = RecognitionSettings()
    var isOn = true

    /// On, because the log is the one account of a tap gone wrong. Only a debug build has one to
    /// write.
    var isLogging = true

    /// Whether the app keeps every reading the trackpad delivers. Off, because it writes to disk
    /// continuously. Stored in release builds too, so no `#if` runs through `SettingsStore`.
    var isRecording = false
}
