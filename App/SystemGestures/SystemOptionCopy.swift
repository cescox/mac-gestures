import Foundation

/// An option's copy, in System Settings' own words: its name, the choice of its row that frees a
/// gesture, and the name of the place it is changed. Every string must match the pane in the
/// language it is read in; each catalog comment says which string macOS spells it with.
extension SystemOption {
    /// The option's name as System Settings spells it.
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

extension SystemOption.Location {
    /// Its name as System Settings spells it.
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
