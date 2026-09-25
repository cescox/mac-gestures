import Foundation
import struct Recognition.Thresholds

extension SettingsStore {
    /// A store on `defaults` that tells nobody unless a test says who is told.
    ///
    /// Labelled `on:` so a call is never read as the app's own constructor with arguments left out.
    convenience init(
        on defaults: UserDefaults,
        loaded: Settings = Settings(),
        pushThresholds: @escaping (Thresholds) -> Void = { _ in },
        pushMultiTap: @escaping (Bool) -> Void = { _ in },
        pushOn: @escaping (Bool) -> Void = { _ in },
        pushLogging: @escaping (Bool) -> Void = { _ in },
        pushRecording: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(
            defaults: defaults, loaded: loaded, pushThresholds: pushThresholds,
            pushMultiTap: pushMultiTap, pushOn: pushOn, pushLogging: pushLogging,
            pushRecording: pushRecording)
    }
}
