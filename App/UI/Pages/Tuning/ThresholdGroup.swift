import Foundation
import struct Recognition.Thresholds

/// One of Tuning's two places as the boxes it draws and the question its Restore Defaults asks.
/// A restore is read off the same boxes, so what is drawn and what is put back cannot come apart.
struct ThresholdGroup {
    let boxes: [Box]
    let restoreQuestion: String
    /// The alert's body: only what the restore leaves alone, since the other surface has its own.
    let restoreMessage: String

    /// One box of a surface: its heading, if it has one, and the rows under it.
    struct Box {
        let title: String?
        let entries: [Entry]
    }

    enum Entry: Hashable {
        case slider(ThresholdSlider)
        case `switch`(ThresholdSwitch)
    }

    var sliders: [ThresholdSlider] {
        boxes.flatMap(\.entries).compactMap {
            if case let .slider(slider) = $0 { slider } else { nil }
        }
    }

    var switches: [ThresholdSwitch] {
        boxes.flatMap(\.entries).compactMap {
            if case let .switch(setting) = $0 { setting } else { nil }
        }
    }

    /// Tap speed gets its own box under its switch, so its row appearing moves nothing but that
    /// box.
    static let onThePage = ThresholdGroup(
        boxes: [
            Box(title: nil, entries: [.switch(.multiTap), .slider(.multiTapInterval)]),
            Box(title: nil, entries: [.switch(.palmGuard)]),
        ],
        restoreQuestion: String(
            localized: "Restore this page to its defaults?",
            comment: """
                Title of the alert confirming the reset of Tuning's own three \
                settings: the Multiple taps switch, the Tap speed slider and the \
                Ignore palm brushes switch.
                """
        ),
        restoreMessage: String(
            localized: "Advanced is not affected.",
            comment: """
                Body of the alert confirming the reset of Tuning's own three \
                settings. Says only what is not affected: the four thresholds behind \
                the Advanced button have a reset of their own.
                """
        )
    )

    /// Behind *Advanced*: answers to a stroke that did not come out as meant.
    static let advanced = ThresholdGroup(
        boxes: [
            Box(
                title: String(
                    localized: "Tap",
                    comment: "Header of the first box in Tuning's Advanced sheet: Tap length and Finger timing."),
                entries: [.slider(.tapWindow), .slider(.togetherInterval)]),
            Box(
                title: String(
                    localized: "Swipe",
                    comment: """
                        Header of the second box in Tuning's Advanced sheet: Finger drift, the \
                        distance past which a tap becomes a swipe.
                        """),
                entries: [.slider(.drift)]),
            Box(
                title: String(
                    localized: "Palm",
                    comment: "Header of the third box in Tuning's Advanced sheet: Ignored border."),
                entries: [.slider(.palmGuardWidth)]),
        ],
        restoreQuestion: String(
            localized: "Restore the default values?",
            comment: "Title of the alert confirming Tuning's Advanced reset."
        ),
        restoreMessage: String(
            localized: "The page behind is not affected.",
            comment: """
                Body of the alert confirming Tuning's Advanced reset. Says only \
                what is not affected: the two switches and Tap speed on the page \
                behind this sheet have a reset of their own.
                """
        )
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
