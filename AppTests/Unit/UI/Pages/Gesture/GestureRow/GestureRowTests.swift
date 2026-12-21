import Foundation
import Testing
import struct Recognition.Gesture

/// What a row's open sheet becomes as what has the gesture changes under it: an explanation
/// follows the gesture's owner, and once nothing has the gesture it goes on to choosing the action,
/// which is what the row was clicked for.
@Suite struct GestureRowTests {
    private typealias Sheet = GestureRow.Sheet

    private static let swipe = Gesture.swipe(fingers: 3, .left)
    private static let move = Gesture.move(fingers: 3)

    @Test func anExplanationWhoseSettingIsTurnedOffGoesOnToChoosingTheAction() {
        let sheet = Sheet.macOS(.spacesWithThreeFingers)

        #expect(sheet.continuing(for: Self.swipe, owner: nil, isScrollZoomOn: false) == .mapping)
    }

    @Test func middleDragTurnedOffFromItsSheetGoesOnToChoosingTheAction() {
        #expect(Sheet.middleDrag.continuing(for: Self.swipe, owner: nil, isScrollZoomOn: false) == .mapping)
    }

    /// Middle Drag's own row has no action to choose, so its sheet closes once macOS lets go.
    @Test func onMiddleDragsRowAnExplanationWhoseSettingIsTurnedOffCloses() {
        let sheet = Sheet.macOS(.spacesWithThreeFingers)

        #expect(sheet.continuing(for: Self.move, owner: nil, isScrollZoomOn: false) == nil)
    }

    @Test func anExplanationFollowsTheGesturesNewOwner() {
        let sheet = Sheet.macOS(.spacesWithThreeFingers)

        #expect(sheet.continuing(for: Self.swipe, owner: .middleDrag, isScrollZoomOn: false) == .middleDrag)
        #expect(
            Sheet.middleDrag.continuing(for: Self.swipe, owner: .macOS(.threeFingerDrag), isScrollZoomOn: false)
                == .macOS(.threeFingerDrag))
    }

    @Test func anExplanationStaysWhileItsOwnerHasTheGesture() {
        let sheet = Sheet.macOS(.spacesWithThreeFingers)

        #expect(
            sheet.continuing(for: Self.swipe, owner: .macOS(.spacesWithThreeFingers), isScrollZoomOn: false)
                == sheet)
    }

    @Test func zoomsWarningClosesOnceZoomsScrollGestureIsOff() {
        let sheet = Sheet.scrollZoom(.control)

        #expect(sheet.continuing(for: Self.move, owner: nil, isScrollZoomOn: true) == sheet)
        #expect(sheet.continuing(for: Self.move, owner: nil, isScrollZoomOn: false) == nil)
    }

    /// Choosing the action is never taken away, even if macOS takes the gesture meanwhile: the
    /// draft would be lost.
    @Test func choosingTheActionStaysWhateverHasTheGesture() {
        #expect(Sheet.mapping.continuing(for: Self.swipe, owner: .macOS(.threeFingerDrag), isScrollZoomOn: false) == .mapping)
    }
}
