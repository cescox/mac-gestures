import Foundation
import struct Recognition.Thresholds

/// The one setting Tap Tuning presents as a switch rather than a slider: the palm guard. An enum,
/// so a further switch is a further case and the count against `Thresholds`' fields still adds up.
enum TapSwitch: CaseIterable {
    case palmGuard

    func isOn(in thresholds: Thresholds) -> Bool {
        switch self {
        case .palmGuard: thresholds.isPalmGuardOn
        }
    }

    func set(_ isOn: Bool, in thresholds: inout Thresholds) {
        switch self {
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
        case .palmGuard:
            String(
                localized: "A palm that grazes the bottom or side edge as your fingers land is not counted as a finger.",
                comment: """
                    Tap Tuning caption under the Ignore palm brushes switch, on the page itself. \
                    Names the edges the pad hatches a border along; the top edge is never one of \
                    them.
                    """
            )
        }
    }
}
