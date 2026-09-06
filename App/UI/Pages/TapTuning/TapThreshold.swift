import Foundation
import struct Recognition.Millimetres
import struct Recognition.Thresholds

/// The four sliders Tap Tuning presents: what each reads and writes, how far it may be moved, and
/// what it is called. A case is named in the engine's words; a title is named so its label rises
/// with the value, and the two need not agree. Takes the `Thresholds` it works on, so what a
/// restore covers is checkable without a view or a store.
enum TapThreshold: CaseIterable {
    case durationCap, travelCap, togetherInterval, multiTapInterval

    // MARK: - Which surface shows which

    /// On the page itself: a preference stated before anything goes wrong, not an answer to
    /// something watched going wrong.
    static let onThePage: [TapThreshold] = [.multiTapInterval]

    /// Behind *Advanced*: each answers a tap that did not come out as meant.
    static let advanced: [TapThreshold] = [.durationCap, .travelCap, .togetherInterval]

    // MARK: - Reading and writing, in the units the slider shows

    /// Milliseconds on screen, seconds underneath, stated once for the three durations. The travel
    /// cap is its own type and converts nothing.
    func displayed(in thresholds: Thresholds) -> Double {
        switch self {
        case .durationCap: thresholds.durationCap * 1000
        case .togetherInterval: thresholds.togetherInterval * 1000
        case .multiTapInterval: thresholds.multiTapInterval * 1000
        case .travelCap: thresholds.travelCap.value
        }
    }

    func set(_ displayed: Double, in thresholds: inout Thresholds) {
        switch self {
        case .durationCap: thresholds.durationCap = displayed / 1000
        case .togetherInterval: thresholds.togetherInterval = displayed / 1000
        case .multiTapInterval: thresholds.multiTapInterval = displayed / 1000
        case .travelCap: thresholds.travelCap = Millimetres(displayed)
        }
    }

    static func restoreDefaults(_ group: [TapThreshold], in thresholds: inout Thresholds) {
        let shipped = Thresholds()
        for threshold in group {
            threshold.set(threshold.displayed(in: shipped), in: &thresholds)
        }
    }

    static func allAreShipped(_ group: [TapThreshold], in thresholds: Thresholds) -> Bool {
        let shipped = Thresholds()
        return group.allSatisfy { $0.displayed(in: thresholds) == $0.displayed(in: shipped) }
    }

    // MARK: - How far it may be moved

    /// The range is the guard: an end sits where the evidence stops supporting a value. Ends differ
    /// where the failures do: a short Tap speed splits a multi-tap and runs the single-tap action
    /// twice, a long one is only slower, so its ceiling is what macOS allows between two clicks.
    /// The shipped default must land on a step, or Restore strands the knob.
    var scale: Scale {
        switch self {
        case .durationCap: Scale(125 ... 500, by: 25)
        // Both ends sit where a tap stops being what is measured: below the near end a five-finger
        // tap is refused for its thumb's roll as the hand lands, and past the far end what passes
        // has stayed down as long as a swipe. Halves, because that roll decides between stops.
        case .travelCap: Scale(1 ... 5, by: 0.5)
        // Chosen, not measured: it describes how a hand synchronises, and the guard is for hands
        // nobody recorded.
        case .togetherInterval: Scale(40 ... 160, by: 10)
        // Falling, and the only one: a longer interval is a slower tap, and `Scale` holds the
        // reflection.
        case .multiTapInterval: Scale(200 ... 800, by: 50, running: .falling)
        }
    }

    // MARK: - What it is called

    var title: String {
        switch self {
        case .durationCap:
            String(localized: "Tap length", comment: "Tap Tuning row label: how long fingers may stay down before it is a hold.")
        case .travelCap:
            String(localized: "Finger drift", comment: "Tap Tuning row label: how far fingers may slide during a tap.")
        case .togetherInterval:
            String(localized: "Finger timing", comment: "Tap Tuning row label: how far apart fingers may land and lift and still be one tap.")
        case .multiTapInterval:
            String(
                localized: "Tap speed",
                comment: "Tap Tuning's row label for how long %@ waits for a further tap."
            )
        }
    }

    var caption: String {
        switch self {
        case .durationCap:
            String(
                localized: "How long your fingers may stay down before it's a hold. Raise it if a tap you meant goes dark under your fingers before you lift.",
                comment: """
                    Tap Tuning caption under Tap length. "Goes dark" describes the pad's own dots \
                    losing their light, which is this threshold's only feedback.
                    """
            )
        case .travelCap:
            String(
                localized: "How far your fingers may slide during a tap. Loosen it if taps are refused for going too far.",
                comment: """
                    Tap Tuning caption under Finger drift. "Going too far" echoes the readout's \
                    own wording for the one refusal the app explains, and the two should be \
                    translated to match.
                    """
            )
        case .togetherInterval:
            String(
                localized: "How far apart your fingers may land and lift and still be one tap. Loosen it if \(Bundle.main.name) counts fewer fingers than you used.",
                comment: """
                    Tap Tuning caption under Finger timing. It is the only one of the three that \
                    is not a property of a tap but a relation between fingers, so the caption \
                    says what it measures before it says what to do about it. %@ is the app's name.
                    """
            )
        case .multiTapInterval:
            String(
                localized: "How long \(Bundle.main.name) waits for a further tap before it acts.",
                comment: """
                    Tap Tuning caption under Tap speed, drawn under the row on the page itself — \
                    the same place the three behind Advanced draw theirs. %@ is the app's name.
                    """
            )
        }
    }

    var ends: (strict: String, forgiving: String) {
        switch self {
        case .durationCap:
            (
                String(localized: "Brief", comment: "The short end of Tap Tuning's Tap length slider."),
                String(localized: "Long", comment: "The long end of Tap Tuning's Tap length slider.")
            )
        case .multiTapInterval:
            (
                String(localized: "Slow", comment: "The unhurried end of Tap Tuning's Tap speed slider."),
                String(localized: "Quick", comment: "The hurried end of Tap Tuning's Tap speed slider.")
            )
        case .travelCap, .togetherInterval:
            (
                String(localized: "Strict", comment: "The unforgiving end of a Tap Tuning slider."),
                String(localized: "Forgiving", comment: "The tolerant end of a Tap Tuning slider.")
            )
        }
    }

    /// The travel cap always shows its decimal, so the widest reading is the top of its scale,
    /// which is what the column beside the sliders is measured on.
    func reading(_ value: Double) -> String {
        switch self {
        case .travelCap:
            String(
                localized: "\(value.formatted(.number.precision(.fractionLength(1)))) mm",
                comment: """
                    The travel cap's live value on Tap Tuning, in millimetres — for example \
                    "2.5 mm". Formatted before it is interpolated, so the decimal separator is \
                    the reader's own.
                    """
            )
        case .durationCap, .togetherInterval, .multiTapInterval:
            String(
                localized: "\(Int(value.rounded())) ms",
                comment: "A duration threshold's live value on Tap Tuning, in milliseconds — for example \"80 ms\"."
            )
        }
    }
}
