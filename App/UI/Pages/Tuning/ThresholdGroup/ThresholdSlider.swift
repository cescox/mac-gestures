import Foundation
import struct Recognition.Millimetres

/// The five sliders Tuning presents. Draws and stores nothing: every function takes the
/// settings it works on.
enum ThresholdSlider: CaseIterable {
    case tapWindow, drift, togetherInterval, multiTapInterval, palmGuardWidth

    // MARK: - Reading and writing, in the units the slider shows

    /// Milliseconds on screen, seconds underneath, for the durations.
    func displayed(in settings: RecognitionSettings) -> Double {
        switch self {
        case .tapWindow: settings.tapWindow * 1000
        case .togetherInterval: settings.togetherInterval * 1000
        case .multiTapInterval: settings.multiTapInterval * 1000
        case .drift: settings.drift.value
        case .palmGuardWidth: settings.palmGuardWidth.value
        }
    }

    func set(_ displayed: Double, in settings: inout RecognitionSettings) {
        switch self {
        case .tapWindow: settings.tapWindow = displayed / 1000
        case .togetherInterval: settings.togetherInterval = displayed / 1000
        case .multiTapInterval: settings.multiTapInterval = displayed / 1000
        case .drift: settings.drift = Millimetres(displayed)
        case .palmGuardWidth: settings.palmGuardWidth = Millimetres(displayed)
        }
    }

    func isShipped(in settings: RecognitionSettings) -> Bool {
        displayed(in: settings) == displayed(in: RecognitionSettings())
    }

    func restoreDefault(in settings: inout RecognitionSettings) {
        set(displayed(in: RecognitionSettings()), in: &settings)
    }

    /// A slider under a switch is kept but ignored while the switch is off.
    func isInForce(in settings: RecognitionSettings) -> Bool {
        governor?.isOn(in: settings) ?? true
    }

    /// The switch on Tuning without which this slider does nothing.
    private var governor: ThresholdSwitch? {
        switch self {
        case .multiTapInterval: .multiTap
        case .palmGuardWidth: .palmGuard
        case .tapWindow, .drift, .togetherInterval: nil
        }
    }

    /// The caption, or while the slider is greyed, the switch it waits for.
    func caption(in settings: RecognitionSettings) -> String {
        guard let governor, !governor.isOn(in: settings) else { return caption }
        return String(
            localized: "Used while \(governor.title) is on.",
            comment: "Tuning caption under a slider that is greyed because the switch it depends on is off. %@ is that switch's title as Tuning shows it, such as Ignore palm brushes.")
    }

    // MARK: - How far it may be moved

    /// Range and step in shown units. The range is the guard. Every default must land on a step,
    /// or Restore strands the knob.
    var scale: Scale {
        switch self {
        case .tapWindow: Scale(125 ... 500, by: 25)
        // Below the low end a thumb's roll refuses a five-finger tap; above the high end a tap
        // would allow what is really a swipe. Halves, since that roll decides one stop from the
        // next.
        case .drift: Scale(1 ... 5, by: 0.5)
        // Chosen, not measured: it describes how a hand synchronises, and the guard is for hands
        // nobody recorded.
        case .togetherInterval: Scale(40 ... 160, by: 10)
        // The only falling scale: a longer interval is a slower tap.
        case .multiTapInterval: Scale(200 ... 800, by: 50, running: .falling)
        // The floor is above zero: the switch is the off. The ceiling stays under where a thumb
        // lands.
        case .palmGuardWidth: Scale(2 ... 10, by: 1)
        }
    }

    // MARK: - What it is called

    var title: String {
        switch self {
        case .tapWindow:
            String(localized: "Tap length", comment: "Tuning row label: how long fingers may stay down before it is a hold.")
        case .drift:
            String(localized: "Finger drift", comment: "Tuning row label: how far fingers may slide and still be a tap; further is a swipe, or a Middle Drag where it is on.")
        case .togetherInterval:
            String(localized: "Finger timing", comment: "Tuning row label: how far apart fingers may land and lift and still be one tap.")
        case .multiTapInterval:
            String(
                localized: "Tap speed",
                comment: "Tuning's row label for how long the app waits for a further tap."
            )
        case .palmGuardWidth:
            String(
                localized: "Ignored border",
                comment: """
                    Tuning row label, behind Advanced: the border along the trackpad's bottom \
                    and side edges inside which a touch is taken for the palm — its width is what \
                    the slider sets, and the Ignore palm brushes switch on the page is what \
                    ignores it.
                    """
            )
        }
    }

    var caption: String {
        switch self {
        case .tapWindow:
            String(
                localized: "How long fingers may stay down for a tap.",
                comment: "Tuning caption under Tap length, behind Advanced."
            )
        case .drift:
            String(
                localized: "Less than this is a tap, more is a swipe or a drag.",
                comment: "Tuning caption under Finger drift, behind Advanced: the one distance that ends a tap's allowance and starts a swipe, or a Middle Drag on a page where it is on."
            )
        case .togetherInterval:
            String(
                localized: "How far apart in time fingers may land, and lift.",
                comment: """
                    Tuning caption under Finger timing, behind Advanced. The only one of the \
                    three that is a relation between fingers rather than a property of a tap.
                    """
            )
        case .multiTapInterval:
            String(
                localized: "How long \(Bundle.main.name) waits for another tap before acting.",
                comment: """
                    Tuning caption under Tap speed, on the page under the Multiple taps \
                    switch. The switch's own caption says what more taps are for; this one says \
                    the slider sets that wait, and that the action is held until it is over — \
                    the one thing a person feels and could not otherwise explain. %@ is the app's name.
                    """
            )
        case .palmGuardWidth:
            String(
                localized: "How far in from the edges a touch counts as a palm.",
                comment: """
                    Tuning caption under Ignored border, behind Advanced: how deep the border \
                    along the bottom and side edges is, inside which the Ignore palm brushes \
                    switch on the page ignores a touch.
                    """
            )
        }
    }

    enum Ends {
        case names(low: String, high: String)
        case symbols(low: String, high: String)
    }

    /// Names the quantity rather than judging it: a threshold is strict from one side, forgiving
    /// from the other.
    var ends: Ends {
        switch self {
        case .tapWindow:
            .names(
                low: String(localized: "Brief", comment: "The short end of Tuning's Tap length slider."),
                high: String(localized: "Long", comment: "The long end of Tuning's Tap length slider.")
            )
        case .multiTapInterval:
            .symbols(low: "tortoise.fill", high: "hare.fill")
        // Far is forgiving for a tap and strict for a swipe, so neither word fits.
        case .drift:
            .names(
                low: String(localized: "Near", comment: "The end of Tuning's Finger drift slider where fingers may move least before a tap becomes a swipe or a drag."),
                high: String(localized: "Far", comment: "The end of Tuning's Finger drift slider where fingers may move furthest before a tap becomes a swipe or a drag.")
            )
        case .togetherInterval:
            .names(
                low: String(localized: "Strict", comment: "The unforgiving end of Tuning's Finger timing slider."),
                high: String(localized: "Forgiving", comment: "The tolerant end of Tuning's Finger timing slider.")
            )
        case .palmGuardWidth:
            .names(
                low: String(localized: "Narrow", comment: "The end of Tuning's Ignored border slider where the border along the trackpad's edges is thinnest."),
                high: String(localized: "Wide", comment: "The end of Tuning's Ignored border slider where the border along the trackpad's edges is widest.")
            )
        }
    }

    /// Formatted before it is worded, so the separator is the reader's.
    func reading(_ value: Double) -> String {
        switch self {
        case .drift:
            Self.millimetres(value.formatted(.number.precision(.fractionLength(1))))
        case .palmGuardWidth:
            Self.millimetres(value.formatted(.number.precision(.fractionLength(0))))
        case .tapWindow, .togetherInterval, .multiTapInterval:
            String(
                localized: "\(Int(value.rounded())) ms",
                comment: "A duration threshold's live value on Tuning, in milliseconds — for example \"80 ms\"."
            )
        }
    }

    private static func millimetres(_ formatted: String) -> String {
        String(
            localized: "\(formatted) mm",
            comment: """
                A distance threshold's live value on Tuning, in millimetres — for example "2.5 mm" \
                for Finger drift or "7 mm" for Ignored border. The number arrives already \
                formatted, so its decimal separator is the reader's own.
                """
        )
    }
}
