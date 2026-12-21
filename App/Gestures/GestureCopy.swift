import Foundation
import enum Recognition.Direction
import struct Recognition.Gesture

/// A gesture's copy: its halves — "3 Fingers", and "2 Taps", "Swipe Left", "Click" or "Middle Drag"
/// — and the title of each offered finger count, "Three Fingers".
///
/// The plural comes from the string catalog, never a `count == 1` test: several languages have more
/// than two forms. None of it can move into a package target, which does not compile a String
/// Catalog, so the lookup would return its key with the number substituted — "1 Taps".
extension Gesture {
    /// The whole gesture on one line — *3 Fingers · 2 Taps*.
    var name: String {
        Separator.drawn(Self.fingers(fingers), shortName)
    }

    /// The half of a gesture that is not its finger count — *2 Taps*, *Swipe Left*, *Click*.
    var shortName: String {
        switch kind {
        case .click: Self.click
        case let .tap(count): Self.taps(count)
        case let .swipe(direction): Self.swipe(direction)
        case .move: Self.middleDrag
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
                How many fingers a gesture is made of — as "3 Fingers" in "3 Fingers · 2 Taps" on \
                Tuning's readout. Every count the trackpad reports reaches this, one included.
                """
        )
    }

    private static func taps(_ count: Int) -> String {
        String(
            localized: "\(count) Taps",
            comment: """
                How many taps a gesture is made of. It shows as the name of its row on a gesture \
                page, which VoiceOver reads as well; as the title of the gesture's sheet, and what \
                VoiceOver calls the sheet for choosing its action; after the page's title, in what \
                VoiceOver reads for the pad demonstrating it; as the first value in "Remove the \
                action from %1$@ with %2$@?"; and as the second half of "3 Fingers · 2 Taps" on \
                Tuning's readout.
                """
        )
    }

    /// The word for pressing the trackpad down, which a tap is not.
    private static let click = String(
        localized: "Click",
        comment: """
            A gesture of pressing the trackpad down until it clicks, with the page's number of \
            fingers, as against touching it lightly, which is a tap. It shows as the name of its \
            row on a gesture page, which VoiceOver reads as well; as the title of the gesture's \
            sheet, and what VoiceOver calls the sheet for choosing its action; after the page's \
            title, in what VoiceOver reads for the pad demonstrating it; as the first value in \
            "Remove the action from %1$@ with %2$@?"; and as the second half of "3 Fingers · \
            Click" on Tuning's readout.
            """
    )

    /// The moving hand holding the middle button, named for the button it holds.
    static let middleDrag = String(
        localized: "Middle Drag",
        comment: """
            The gesture of moving the page's number of fingers on the trackpad while the app holds \
            the middle mouse button down, as a mouse's middle-button drag pans the view in 3D and \
            design apps. It shows as the title of its switch row on a gesture page, which VoiceOver \
            reads as well; after the page's title, in what VoiceOver reads for the pad \
            demonstrating it; and in the Debug Log line for a swipe it holds back.
            """
    )

    private static func swipe(_ direction: Direction) -> String {
        switch direction {
        case .up:
            String(
                localized: "Swipe Up",
                comment: """
                    A swipe's direction: fingers went up the trackpad, away from the person. It \
                    shows as the name of its row on a gesture page, which VoiceOver reads as well; \
                    as the title of the gesture's sheet, and what VoiceOver calls the sheet for \
                    choosing its action; after the page's title, in what VoiceOver reads for the \
                    pad demonstrating it; as the first value in "Remove the action from %1$@ with \
                    %2$@?"; and as the second half of "3 Fingers · Swipe Up" on Tuning's readout.
                    """
            )
        case .down:
            String(
                localized: "Swipe Down",
                comment: """
                    A swipe's direction: fingers went down the trackpad, towards the person. It \
                    shows as the name of its row on a gesture page, which VoiceOver reads as well; \
                    as the title of the gesture's sheet, and what VoiceOver calls the sheet for \
                    choosing its action; after the page's title, in what VoiceOver reads for the \
                    pad demonstrating it; as the first value in "Remove the action from %1$@ with \
                    %2$@?"; and as the second half of "3 Fingers · Swipe Down" on Tuning's \
                    readout.
                    """
            )
        case .left:
            String(
                localized: "Swipe Left",
                comment: """
                    A swipe's direction: fingers went left across the trackpad. It shows as the \
                    name of its row on a gesture page, which VoiceOver reads as well; as the title \
                    of the gesture's sheet, and what VoiceOver calls the sheet for choosing its \
                    action; after the page's title, in what VoiceOver reads for the pad \
                    demonstrating it; as the first value in "Remove the action from %1$@ with \
                    %2$@?"; and as the second half of "3 Fingers · Swipe Left" on Tuning's \
                    readout.
                    """
            )
        case .right:
            String(
                localized: "Swipe Right",
                comment: """
                    A swipe's direction: fingers went right across the trackpad. It shows as the \
                    name of its row on a gesture page, which VoiceOver reads as well; as the title \
                    of the gesture's sheet, and what VoiceOver calls the sheet for choosing its \
                    action; after the page's title, in what VoiceOver reads for the pad \
                    demonstrating it; as the first value in "Remove the action from %1$@ with \
                    %2$@?"; and as the second half of "3 Fingers · Swipe Right" on Tuning's \
                    readout.
                    """
            )
        }
    }
}
