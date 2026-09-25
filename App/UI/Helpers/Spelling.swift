import Foundation
import enum Recognition.Direction
import enum Recognition.Gesture

/// How a gesture's counts read to a person: "3 Fingers", "2 Taps". Plurals come from the catalog,
/// never a `count == 1` test: several languages have more than two forms. Neither can move into a
/// package target: only Xcode compiles a String Catalog, and a package would return the key with
/// the number substituted, "1 Taps".
extension Gesture {
    /// The whole gesture on one line — *3 Fingers · 2 Taps*.
    var name: String {
        Display.joined(Self.fingers(fingers), label)
    }

    /// The half of a gesture that is not its finger count: *2 Taps*, *Swipe Left*.
    var label: String {
        switch self {
        case let .taps(_, count): Self.taps(count)
        case let .swipe(_, direction): Self.swipe(direction)
        }
    }

    /// Not the sidebar's spelling: `Page` has an entry per offered count, but the recogniser
    /// reports every count it sees.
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
