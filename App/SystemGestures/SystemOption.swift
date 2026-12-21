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
    /// *Apps*, a pinch with thumb and three fingers. It has no switch of its own, and its key stays
    /// on while Show Desktop is, so it can read as on when it is off.
    case apps
    /// *Show Desktop*, a spread with thumb and three fingers.
    case showDesktop

    /// The key System Settings writes in the trackpad's domain, never the global mirror's.
    var key: String {
        switch self {
        case .lookUp: "TrackpadThreeFingerTapGesture"
        case .threeFingerDrag: "TrackpadThreeFingerDrag"
        case .pagesWithThreeFingers, .spacesWithThreeFingers: "TrackpadThreeFingerHorizSwipeGesture"
        case .spacesWithFourFingers: "TrackpadFourFingerHorizSwipeGesture"
        case .missionControlWithThreeFingers, .appExposeWithThreeFingers: "TrackpadThreeFingerVertSwipeGesture"
        case .missionControlWithFourFingers, .appExposeWithFourFingers: "TrackpadFourFingerVertSwipeGesture"
        case .apps: "TrackpadFourFingerPinchGesture"
        case .showDesktop: "TrackpadFiveFingerPinchGesture"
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
            .missionControlWithFourFingers, .appExposeWithFourFingers, .apps, .showDesktop:
            .number(2)
        }
    }

    /// The row of System Settings it is a choice of, which a setting's two finger counts share.
    var row: SystemOption {
        switch self {
        case .spacesWithFourFingers: .spacesWithThreeFingers
        case .missionControlWithFourFingers: .missionControlWithThreeFingers
        case .appExposeWithFourFingers: .appExposeWithThreeFingers
        case .lookUp, .threeFingerDrag, .pagesWithThreeFingers, .spacesWithThreeFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers, .apps, .showDesktop:
            self
        }
    }

    /// Whether the pane moves the two together: one key and one value, as Mission Control and App
    /// Exposé are.
    func sharesChoice(with other: SystemOption) -> Bool {
        self != other && key == other.key && onValue == other.onValue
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
        case .showDesktop:
            DockSwitch(key: "showDesktopGestureEnabled", isOnWhenUnwritten: true)
        case .lookUp, .threeFingerDrag, .pagesWithThreeFingers, .spacesWithThreeFingers,
            .spacesWithFourFingers, .apps:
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
        case .pagesWithThreeFingers: gesture.isSwipeOrMove(fingers: 3...3, in: [.left, .right])
        case .spacesWithThreeFingers: gesture.isSwipeOrMove(fingers: 3..., in: [.left, .right])
        case .spacesWithFourFingers: gesture.isSwipeOrMove(fingers: 4..., in: [.left, .right])
        case .missionControlWithThreeFingers: gesture.isSwipeOrMove(fingers: 3..., in: [.up])
        case .appExposeWithThreeFingers: gesture.isSwipeOrMove(fingers: 3..., in: [.down])
        case .missionControlWithFourFingers: gesture.isSwipeOrMove(fingers: 4..., in: [.up])
        case .appExposeWithFourFingers: gesture.isSwipeOrMove(fingers: 4..., in: [.down])
        // Five fingers dragging can read to macOS as a pinch or a spread.
        case .apps, .showDesktop: gesture.isMove(fingers: 5)
        }
    }

    var location: SystemSettings.Location {
        switch self {
        case .lookUp: .pointAndClick
        case .threeFingerDrag: .pointerControl
        case .pagesWithThreeFingers, .spacesWithThreeFingers, .spacesWithFourFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .missionControlWithFourFingers, .appExposeWithFourFingers, .apps, .showDesktop:
            .moreGestures
        }
    }
}

private extension Gesture {
    func isTap(fingers: Int) -> Bool {
        if case .tap = kind { self.fingers == fingers } else { false }
    }

    func isMove(fingers: Int) -> Bool {
        if case .move = kind { self.fingers == fingers } else { false }
    }

    /// A move goes every way, so a setting that takes one swipe of its count takes it.
    func isSwipeOrMove(fingers: some RangeExpression<Int>, in directions: Set<Direction>) -> Bool {
        switch kind {
        case let .swipe(direction):
            fingers.contains(self.fingers) && directions.contains(direction)
        case .move: fingers.contains(self.fingers)
        case .click, .tap: false
        }
    }
}
