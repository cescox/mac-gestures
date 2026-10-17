import Foundation

/// The two settings Tuning presents as switches: multiple taps and the palm guard. An enum, like
/// `ThresholdSlider`, so a test can count its cases against `RecognitionSettings`' fields. It
/// draws and stores nothing.
enum ThresholdSwitch: CaseIterable {
    case multiTap, palmGuard

    func isOn(in settings: RecognitionSettings) -> Bool {
        switch self {
        case .multiTap: settings.isMultiTapOn
        case .palmGuard: settings.isPalmGuardOn
        }
    }

    func set(_ isOn: Bool, in settings: inout RecognitionSettings) {
        switch self {
        case .multiTap: settings.isMultiTapOn = isOn
        case .palmGuard: settings.isPalmGuardOn = isOn
        }
    }

    /// Whether this one is still what the app ships with.
    func isShipped(in settings: RecognitionSettings) -> Bool {
        isOn(in: settings) == isOn(in: RecognitionSettings())
    }

    /// Puts this one back to what the app ships with, and nothing else.
    func restoreDefault(in settings: inout RecognitionSettings) {
        set(isOn(in: RecognitionSettings()), in: &settings)
    }

    // MARK: - What it is called

    var title: String {
        switch self {
        case .multiTap:
            String(
                localized: "Multiple taps",
                comment: """
                    Tuning's switch label, above the Tap speed slider it governs. A noun \
                    phrase naming the feature, as macOS titles its own switches, never a verb. \
                    Off, every tap acts the moment the fingers lift.
                    """
            )
        case .palmGuard:
            String(
                localized: "Ignore palm brushes",
                comment: """
                    Tuning's switch label. "Brushes", not touches: a palm that rests on the \
                    trackpad is ignored already; this ignores one that only grazes the bottom or \
                    side edge in the instant the fingers land.
                    """
            )
        }
    }

    var caption: String {
        switch self {
        case .multiTap:
            String(
                localized: "Tap twice or more for a different action.",
                comment: """
                    Tuning caption under the Multiple taps switch. Says what more taps are \
                    for; the wait they cost is said by the Tap speed row under it, which is shown \
                    only while the switch is on.
                    """
            )
        case .palmGuard:
            String(
                localized: "A palm grazing the edge is not counted as a finger.",
                comment: """
                    Tuning caption under the Ignore palm brushes switch. The edge is the \
                    border the pad hatches along the bottom and sides; the top edge is never \
                    part of it, and "grazing" is a palm that lands only there as the fingers \
                    land.
                    """
            )
        }
    }
}
