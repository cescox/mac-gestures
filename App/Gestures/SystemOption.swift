import Foundation
import enum Recognition.Direction
import enum Recognition.Gesture

/// One System Settings option that makes macOS act on a gesture itself while it is on. Which
/// gestures it takes is a rule, never a list. Only `onValue` means on, so an unknown value reads as
/// off and a binding keeps firing. Cases are asked in order, the first match owning the gesture.
enum SystemOption: CaseIterable, Sendable {
    /// *Look up & data detectors*, set to *Tap with Three Fingers*. macOS also moves it itself, so
    /// it is watched, not checked at bind time.
    case lookUp
    /// *Dragging style*, set to *Three Finger Drag* in Accessibility › Pointer Control.
    case threeFingerDrag
    /// *Swipe between pages*, set to *Swipe with Three Fingers* or *Swipe with Two or Three
    /// Fingers*, which write the same value.
    case pagesWithThreeFingers
    /// *Swipe between full-screen applications* with three fingers: three and more. Before the
    /// four-finger case, since this choice leaves the four-finger key on as well.
    case spacesWithThreeFingers
    /// The same option with four fingers: four and five.
    case spacesWithFourFingers
    /// *Mission Control* with three fingers. It shares its key with *App Exposé*; the Dock's switch
    /// says which is on.
    case missionControlWithThreeFingers
    /// *App Exposé* with three fingers.
    case appExposeWithThreeFingers
    /// *Mission Control* with four fingers.
    case missionControlWithFourFingers
    /// *App Exposé* with four fingers.
    case appExposeWithFourFingers

    /// The key System Settings writes in the trackpad's domain, never the global mirror's.
    var key: String {
        switch self {
        case .lookUp: "TrackpadThreeFingerTapGesture"
        case .threeFingerDrag: "TrackpadThreeFingerDrag"
        case .pagesWithThreeFingers, .spacesWithThreeFingers: "TrackpadThreeFingerHorizSwipeGesture"
        case .spacesWithFourFingers: "TrackpadFourFingerHorizSwipeGesture"
        case .missionControlWithThreeFingers, .appExposeWithThreeFingers: "TrackpadThreeFingerVertSwipeGesture"
        case .missionControlWithFourFingers, .appExposeWithFourFingers: "TrackpadFourFingerVertSwipeGesture"
        }
    }

    /// What a trackpad key holds. A bool and 1 are different values, though `defaults read` prints
    /// both alike.
    enum Value: Equatable, Sendable {
        case number(Int)
        case bool(Bool)
    }

    /// The value under which the option is on; options sharing a key differ by it.
    var onValue: Value {
        switch self {
        case .threeFingerDrag: .bool(true)
        case .pagesWithThreeFingers: .number(1)
        default: .number(2)
        }
    }

    /// The Dock's own on/off switch, where the pane keeps one apart from the trackpad key.
    struct DockSwitch: Equatable {
        let key: String
        let isOnWhenUnwritten: Bool
    }

    /// The Dock's switch for this option, or nil. The unwritten defaults differ between the two.
    var dockSwitch: DockSwitch? {
        switch self {
        case .missionControlWithThreeFingers, .missionControlWithFourFingers:
            DockSwitch(key: "showMissionControlGestureEnabled", isOnWhenUnwritten: true)
        case .appExposeWithThreeFingers, .appExposeWithFourFingers:
            DockSwitch(key: "showAppExposeGestureEnabled", isOnWhenUnwritten: false)
        default: nil
        }
    }

    func takes(_ gesture: Gesture) -> Bool {
        switch self {
        case .lookUp: gesture.isTap(fingers: 3)
        // Three fingers moving are the drag.
        case .threeFingerDrag:
            gesture == .click(fingers: 3)
                || gesture.isSwipe(fingers: 3...3, in: Set(Direction.allCases))
        // Four fingers under this choice scroll rather than go back.
        case .pagesWithThreeFingers: gesture.isSwipe(fingers: 3...3, in: [.left, .right])
        case .spacesWithThreeFingers: gesture.isSwipe(fingers: 3..., in: [.left, .right])
        case .spacesWithFourFingers: gesture.isSwipe(fingers: 4..., in: [.left, .right])
        case .missionControlWithThreeFingers: gesture.isSwipe(fingers: 3..., in: [.up])
        case .appExposeWithThreeFingers: gesture.isSwipe(fingers: 3..., in: [.down])
        case .missionControlWithFourFingers: gesture.isSwipe(fingers: 4..., in: [.up])
        case .appExposeWithFourFingers: gesture.isSwipe(fingers: 4..., in: [.down])
        }
    }

    /// Where in System Settings an option is changed. Every anchor must be one macOS answers to: an
    /// unknown one opens the pane wherever it was left.
    enum Location: Sendable {
        /// The Trackpad pane's Point & Click tab, where Look up is.
        case pointAndClick
        /// The Trackpad pane's More Gestures tab, where every swipe option is.
        case moreGestures
        /// Accessibility's Pointer Control, which holds Three Finger Drag.
        case pointerControl

        var url: URL {
            switch self {
            case .pointAndClick:
                SystemSettings.link(to: "com.apple.preference.trackpad?PointAndClick")
            case .moreGestures:
                SystemSettings.link(to: "com.apple.preference.trackpad?MoreGestures")
            case .pointerControl:
                SystemSettings.link(to: "com.apple.preference.universalaccess?PointerControl")
            }
        }

        var name: String {
            switch self {
            case .pointAndClick:
                String(
                    localized: "Point & Click",
                    comment: """
                        The tab of the Trackpad pane that Look up & data detectors sits on, named \
                        in the sheet behind a gesture page's note, on the path to the setting. \
                        Must match System Settings › Trackpad in this language: the Trackpad \
                        extension's string Point & Click.
                        """)
            case .moreGestures:
                String(
                    localized: "More Gestures",
                    comment: """
                        The tab of the Trackpad pane that the swipe options sit on, named in the \
                        sheet behind a gesture page's note, on the path to the setting. Must \
                        match System Settings › Trackpad in this language: the Trackpad \
                        extension's string More Gestures.
                        """)
            case .pointerControl:
                String(
                    localized: "Pointer Control",
                    comment: """
                        The page of the Accessibility pane that Three Finger Drag sits under, \
                        named in the sheet behind the Three Fingers page's Click and swipe rows, \
                        on the path to the setting. Must match System Settings › Accessibility in \
                        this language: the Accessibility extension's search term \
                        AX_FEATURE_POINTERCONTROL.
                        """)
            }
        }
    }

    var location: Location {
        switch self {
        case .lookUp: .pointAndClick
        case .threeFingerDrag: .pointerControl
        default: .moreGestures
        }
    }

    // MARK: - The pane's copy

    var name: String {
        switch self {
        case .lookUp:
            String(
                localized: "Look up & data detectors",
                comment: """
                    The macOS trackpad option that hands three-finger taps to Look up, named in \
                    the sheet behind the Three Fingers page's note and in the log line for a tap \
                    withheld for it. Must match System Settings › Trackpad › Point & Click in this \
                    language: the Trackpad extension's string GNAME_LOOKUP.
                    """)
        case .threeFingerDrag:
            String(
                localized: "Three Finger Drag",
                comment: """
                    The macOS accessibility choice that makes three fingers moving drag things, \
                    named in the sheet behind the Three Fingers page's Click and swipe rows and in \
                    the log line for a click or swipe withheld for it. Must match the choice of \
                    the Dragging style pop-up behind System Settings › Accessibility › Pointer \
                    Control › Trackpad Options… in this language: the Accessibility extension's \
                    string pointerControl.trackpadOptions.draggingStyle.threeFinger.
                    """)
        case .pagesWithThreeFingers:
            String(
                localized: "Swipe between pages",
                comment: """
                    The macOS trackpad option that hands three-finger swipes left and right to \
                    going back and forward, named in the sheet behind the Three Fingers page's \
                    note and in the log line for a swipe withheld for it. Must match System Settings › \
                    Trackpad › More Gestures in this language: the Trackpad extension's string \
                    GNAME_NAVIGATION.
                    """)
        case .spacesWithThreeFingers, .spacesWithFourFingers:
            String(
                localized: "Swipe between full-screen applications",
                comment: """
                    The macOS trackpad option that hands three- or four-finger swipes left and \
                    right to switching spaces, named in the sheet behind a gesture page's note \
                    and in the log line for a swipe withheld for it. Must match System Settings › \
                    Trackpad › More Gestures in this language: the Trackpad extension's string \
                    GNAME_DASHBOARD.
                    """)
        case .missionControlWithThreeFingers, .missionControlWithFourFingers:
            String(
                localized: "Mission Control",
                comment: """
                    The macOS trackpad option that hands three- or four-finger swipes up to \
                    Mission Control, named in the sheet behind a gesture page's note and in the \
                    log line for a swipe withheld for it. Must match System Settings › Trackpad › More \
                    Gestures in this language: the Trackpad extension's string \
                    GNAME_MISSIONCONTROL.
                    """)
        case .appExposeWithThreeFingers, .appExposeWithFourFingers:
            String(
                localized: "App Exposé",
                comment: """
                    The macOS trackpad option that hands three- or four-finger swipes down to App \
                    Exposé, named in the sheet behind a gesture page's note and in the log line \
                    for a swipe withheld for it. Must match System Settings › Trackpad › More Gestures \
                    in this language: the Trackpad extension's string GNAME_APPEXPOSE.
                    """)
        }
    }

    /// The choice of the option's row, other than Off, under which macOS lets go of a gesture of
    /// `fingers`, or nil where only Off frees it. A swipe option's four-finger choice takes four
    /// and five as well, so it frees three alone.
    func otherChoice(freeing fingers: Int) -> String? {
        switch self {
        case .lookUp:
            String(
                localized: "Force Click with One Finger",
                comment: """
                    The choice of Look up & data detectors that frees three-finger taps, offered \
                    in the second step of the sheet behind a tap row's note. Must match the pop-up \
                    in System Settings › Trackpad › Point & Click in this language: the Trackpad \
                    extension's string GNAME_LOOKUP_FORCECLICK.
                    """)
        // Every other dragging style frees it, which no single name says.
        case .threeFingerDrag:
            nil
        case .pagesWithThreeFingers:
            String(
                localized: "Scroll Left or Right with Two Fingers",
                comment: """
                    The choice of Swipe between pages that frees three-finger swipes left and \
                    right, offered in the second step of the sheet behind a swipe row's note. Must \
                    match the pop-up in System Settings › Trackpad › More Gestures in this \
                    language: the Trackpad extension's string GNAME_NAVIGATION_EDGE.
                    """)
        case .spacesWithThreeFingers where fingers == 3:
            String(
                localized: "Swipe Left or Right with Four Fingers",
                comment: """
                    The choice of Swipe between full-screen applications that frees three-finger \
                    swipes left and right, offered in the second step of the sheet behind a swipe \
                    row's note. Must match the pop-up in System Settings › Trackpad › More \
                    Gestures in this language: the Trackpad extension's string \
                    GNAME_DASHBOARD_H4FINGER.
                    """)
        case .missionControlWithThreeFingers where fingers == 3:
            String(
                localized: "Swipe Up with Four Fingers",
                comment: """
                    The choice of Mission Control that frees three-finger swipes up, offered in \
                    the second step of the sheet behind a swipe row's note. Must match the pop-up \
                    in System Settings › Trackpad › More Gestures in this language: the Trackpad \
                    extension's string GNAME_MISSIONCONTROL_V4FINGER.
                    """)
        case .appExposeWithThreeFingers where fingers == 3:
            String(
                localized: "Swipe Down with Four Fingers",
                comment: """
                    The choice of App Exposé that frees three-finger swipes down, offered in the \
                    second step of the sheet behind a swipe row's note. Must match the pop-up in \
                    System Settings › Trackpad › More Gestures in this language: the Trackpad \
                    extension's string GNAME_APPEXPOSE_V4FINGER.
                    """)
        case .spacesWithThreeFingers, .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .spacesWithFourFingers, .missionControlWithFourFingers, .appExposeWithFourFingers:
            nil
        }
    }
}

private extension Gesture {
    func isTap(fingers: Int) -> Bool {
        kind == .taps && self.fingers == fingers
    }

    func isSwipe(fingers: some RangeExpression<Int>, in directions: Set<Direction>) -> Bool {
        if case let .swipe(count, direction) = self {
            fingers.contains(count) && directions.contains(direction)
        } else {
            false
        }
    }
}
