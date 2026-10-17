import Foundation
import enum Recognition.Direction
import struct Recognition.Gesture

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
        case .lookUp, .spacesWithThreeFingers, .spacesWithFourFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .missionControlWithFourFingers, .appExposeWithFourFingers:
            .number(2)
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
        case .lookUp, .threeFingerDrag, .pagesWithThreeFingers, .spacesWithThreeFingers,
            .spacesWithFourFingers:
            nil
        }
    }

    func takes(_ gesture: Gesture) -> Bool {
        switch self {
        case .lookUp: gesture.isTap(fingers: 3)
        // Three fingers moving are the drag.
        case .threeFingerDrag:
            switch gesture.kind {
            case .click, .swipe, .move: gesture.fingers == 3
            case .tap: false
            }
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
    }

    var location: Location {
        switch self {
        case .lookUp: .pointAndClick
        case .threeFingerDrag: .pointerControl
        case .pagesWithThreeFingers, .spacesWithThreeFingers, .spacesWithFourFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .missionControlWithFourFingers, .appExposeWithFourFingers:
            .moreGestures
        }
    }
}

private extension Gesture {
    func isTap(fingers: Int) -> Bool {
        if case .tap = kind { self.fingers == fingers } else { false }
    }

    func isSwipe(fingers: some RangeExpression<Int>, in directions: Set<Direction>) -> Bool {
        switch kind {
        case let .swipe(direction):
            fingers.contains(self.fingers) && directions.contains(direction)
        case .click, .tap, .move: false
        }
    }
}
