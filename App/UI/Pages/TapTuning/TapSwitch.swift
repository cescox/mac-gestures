import Foundation
import struct Recognition.Thresholds

/// The two settings Tap Tuning presents as switches rather than sliders: multiple taps and the palm
/// guard. An enum, so a further switch is a further case and the count against `Thresholds`' fields
/// still adds up.
enum TapSwitch: CaseIterable {
    case multiTap, palmGuard

    func isOn(in thresholds: Thresholds) -> Bool {
        switch self {
        case .multiTap: thresholds.isMultiTapOn
        case .palmGuard: thresholds.isPalmGuardOn
        }
    }

    func set(_ isOn: Bool, in thresholds: inout Thresholds) {
        switch self {
        case .multiTap: thresholds.isMultiTapOn = isOn
        case .palmGuard: thresholds.isPalmGuardOn = isOn
        }
    }

    func isShipped(in thresholds: Thresholds) -> Bool {
        isOn(in: thresholds) == isOn(in: Thresholds())
    }

    func restoreDefault(in thresholds: inout Thresholds) {
        set(isOn(in: Thresholds()), in: &thresholds)
    }

    // MARK: - What it is called

    var title: String {
        switch self {
        case .multiTap:
            String(
                localized: "Multiple taps",
                comment: """
                    Tap Tuning's switch label, above the Tap speed slider it governs. A noun \
                    phrase naming the feature, as macOS titles its own switches, never a verb. \
                    Off, every tap acts the moment the fingers lift.
                    """
            )
        case .palmGuard:
            String(
                localized: "Ignore palm brushes",
                comment: """
                    Tap Tuning's switch label. "Brushes", not touches: a palm that rests on the \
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
                    Tap Tuning caption under the Multiple taps switch. Says what more taps are \
                    for; the wait they cost is said by the Tap speed row under it, which is shown \
                    only while the switch is on.
                    """
            )
        case .palmGuard:
            String(
                localized: "A palm grazing the edge is not counted as a finger.",
                comment: """
                    Tap Tuning caption under the Ignore palm brushes switch. The edge is the \
                    border the pad hatches along the bottom and sides; the top edge is never \
                    part of it, and "grazing" is a palm that lands only there as the fingers \
                    land.
                    """
            )
        }
    }
}
