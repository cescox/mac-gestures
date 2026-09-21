import Foundation
import struct Recognition.Thresholds

/// One of Tuning's two surfaces, the page or the sheet behind *Advanced*, as the settings it shows.
/// What it shows is what its Restore Defaults puts back and what greys that button, so both read
/// one group.
struct ThresholdGroup {
    let sliders: [ThresholdSlider]
    let switches: [ThresholdSwitch]

    /// Set on the page itself: each is a preference you can state before anything goes wrong.
    static let onThePage = ThresholdGroup(
        sliders: [.multiTapInterval], switches: [.multiTap, .palmGuard]
    )

    /// One box of the sheet: its heading, and the sliders under it.
    struct Box {
        let title: String
        let sliders: [ThresholdSlider]
    }

    /// The sheet's three boxes, in order, one per question. Held here so the sheet draws what the
    /// grouping says.
    static let advancedBoxes: [Box] = [
        Box(
            title: String(
                localized: "Tap",
                comment: "Header of the first box in Tuning's Advanced sheet: Tap length and Finger timing."),
            sliders: [.tapWindow, .togetherInterval]),
        Box(
            title: String(
                localized: "Swipe",
                comment: """
                    Header of the second box in Tuning's Advanced sheet: Finger drift, the \
                    distance past which a tap becomes a swipe.
                    """),
            sliders: [.drift]),
        Box(
            title: String(
                localized: "Palm",
                comment: "Header of the third box in Tuning's Advanced sheet: Ignored border."),
            sliders: [.palmGuardWidth]),
    ]

    /// Behind *Advanced*: each answers a stroke that did not come out as meant.
    static let advanced = ThresholdGroup(
        sliders: advancedBoxes.flatMap(\.sliders), switches: []
    )

    func restoreDefaults(in thresholds: inout Thresholds) {
        for slider in sliders { slider.restoreDefault(in: &thresholds) }
        for toggle in switches { toggle.restoreDefault(in: &thresholds) }
    }

    func allAreShipped(in thresholds: Thresholds) -> Bool {
        sliders.allSatisfy { $0.isShipped(in: thresholds) }
            && switches.allSatisfy { $0.isShipped(in: thresholds) }
    }
}
