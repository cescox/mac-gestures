import Foundation
import enum Recognition.Direction
import enum Recognition.Gesture

/// One System Settings option that makes macOS act on a gesture itself while it is on. Which
/// gestures it takes is a rule, never a list. Only `onValue` means on: anything else reads as off,
/// so a setting macOS moves leaves the app firing. Cases are asked in order, and the first that
/// is on and takes a gesture owns it.
enum SystemGesture: CaseIterable, Sendable {
    /// *Look up & data detectors*, set to *Tap with Three Fingers*. macOS also moves it itself, so
    /// it is watched, not checked at bind time.
    case lookUp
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
        case .pagesWithThreeFingers, .spacesWithThreeFingers: "TrackpadThreeFingerHorizSwipeGesture"
        case .spacesWithFourFingers: "TrackpadFourFingerHorizSwipeGesture"
        case .missionControlWithThreeFingers, .appExposeWithThreeFingers: "TrackpadThreeFingerVertSwipeGesture"
        case .missionControlWithFourFingers, .appExposeWithFourFingers: "TrackpadFourFingerVertSwipeGesture"
        }
    }

    /// Two options sharing a key at different values are two: the three-finger horizontal key is
    /// *pages* at one and *spaces* at two.
    var onValue: Int {
        switch self {
        case .pagesWithThreeFingers: 1
        default: 2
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

    // MARK: - The pane's words

    /// The Trackpad pane, as deep as a link goes. The old preference-pane identifier, which macOS
    /// keeps wired to the modern pane and which reaches back to the oldest macOS supported.
    /// Force-unwrapped: a literal that will not parse fails on first use, in testing.
    static let trackpadSettings = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad")!

    static let openTrackpadSettings = String(
        localized: "Open Trackpad Settings…",
        comment: """
            Button that opens System Settings at the Trackpad pane — on the sheet behind a gesture \
            page's note, and under the steps on onboarding's four-finger middle-click offer. The \
            ellipsis says another window follows.
            """)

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

    /// The heading it sits under in the Trackpad pane. A link reaches the pane and no deeper.
    var heading: String {
        switch self {
        case .lookUp:
            String(
                localized: "Point & Click",
                comment: """
                    The heading of the Trackpad pane that Look up & data detectors sits under, \
                    named in the sheet behind a gesture page's note, on the path to the setting. \
                    Must match System Settings › Trackpad in this language: the Trackpad \
                    extension's string Point & Click.
                    """)
        default:
            String(
                localized: "More Gestures",
                comment: """
                    The heading of the Trackpad pane that the swipe options sit under, named in \
                    the sheet behind a gesture page's note, on the path to the setting. Must match \
                    System Settings › Trackpad in this language: the Trackpad extension's string \
                    More Gestures.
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
