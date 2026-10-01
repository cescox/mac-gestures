import Foundation
import enum Recognition.Direction
import enum Recognition.Gesture

/// A gesture's copy: its halves ("3 Fingers", "2 Taps") and each finger count's title.
///
/// The plural comes from the catalog, never a `count == 1` test. Not movable into a package target:
/// it does not compile a String Catalog, so the lookup would read "1 Taps".
extension Gesture {
    /// The whole gesture on one line — *3 Fingers · 2 Taps*.
    var name: String {
        Separator.drawn(Self.fingers(fingers), shortName)
    }

    /// The half of a gesture that is not its finger count — *2 Taps*, *Swipe Left*, *Click*.
    var shortName: String {
        switch self {
        case .click: Self.click
        case let .taps(_, count): Self.taps(count)
        case let .swipe(_, direction): Self.swipe(direction)
        }
    }

    /// What a page of `fingers` is titled — *Three Fingers*. Title case, as macOS titles a
    /// navigation row. One title per offered count, never a spelled number glued to a noun: they do
    /// not compose across languages. A count nothing offers has no entry, and asking for one is a
    /// bug in the caller.
    static func title(fingers: Int) -> String {
        switch fingers {
        case 3:
            String(
                localized: "Three Fingers",
                comment: """
                    Title of the three-finger gesture page: its sidebar row, the window while it \
                    shows, and the first half of what VoiceOver reads for the pad demonstrating a \
                    gesture on it.
                    """)
        case 4:
            String(
                localized: "Four Fingers",
                comment: """
                    Title of the four-finger gesture page: its sidebar row, the window while it \
                    shows, and the first half of what VoiceOver reads for the pad demonstrating a \
                    gesture on it.
                    """)
        case 5:
            String(
                localized: "Five Fingers",
                comment: """
                    Title of the five-finger gesture page: its sidebar row, the window while it \
                    shows, and the first half of what VoiceOver reads for the pad demonstrating a \
                    gesture on it.
                    """)
        default: fatalError("Gesture.title has no entry for \(fingers) fingers — add one when OfferedGestures.fingerCounts changes.")
        }
    }

    /// The finger-count half of `name` — *3 Fingers* — for any count, one included, since the
    /// recogniser reports every count it sees. Not the title, which has an entry per offered count
    /// only.
    private static func fingers(_ count: Int) -> String {
        String(
            localized: "\(count) Fingers",
            comment: """
                How many fingers a gesture is made of, on Tuning's readout — as "3 Fingers" in \
                "3 Fingers · 2 Taps". Every count the trackpad reports reaches this, one included.
                """
        )
    }

    private static func taps(_ count: Int) -> String {
        String(
            localized: "\(count) Taps",
            comment: """
                How many taps a gesture is made of — a row on a gesture page, and the second half \
                of "3 Fingers · 2 Taps" on Tuning's readout.
                """
        )
    }

    /// The word for pressing the trackpad down, which a tap is not.
    private static let click = String(
        localized: "Click",
        comment: """
            A gesture of pressing the trackpad down until it clicks, with the page's number of \
            fingers, as against touching it lightly, which is a tap. The name of its row on a \
            gesture page, and the second half of "3 Fingers · Click" on Tuning's readout.
            """
    )

    private static func swipe(_ direction: Direction) -> String {
        switch direction {
        case .up:
            String(
                localized: "Swipe Up",
                comment: """
                    A swipe's direction, as "3 Fingers · Swipe Up" on Tuning's readout when \
                    fingers went up the trackpad, away from the person.
                    """
            )
        case .down:
            String(
                localized: "Swipe Down",
                comment: """
                    A swipe's direction, as "3 Fingers · Swipe Down" on Tuning's readout when \
                    fingers went down the trackpad, towards the person.
                    """
            )
        case .left:
            String(
                localized: "Swipe Left",
                comment: "A swipe's direction, as \"3 Fingers · Swipe Left\" on Tuning's readout."
            )
        case .right:
            String(
                localized: "Swipe Right",
                comment: "A swipe's direction, as \"3 Fingers · Swipe Right\" on Tuning's readout."
            )
        }
    }
}
