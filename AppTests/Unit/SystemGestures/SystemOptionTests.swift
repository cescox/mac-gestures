import enum Recognition.Direction
import struct Recognition.Gesture
import Testing

/// What each option takes and where it is changed, pinned per option.
@Suite struct SystemOptionTests {
    /// With Three Finger Drag on, three fingers moving drag what is under the pointer, so the
    /// three-finger click and swipes are macOS's; nothing of four or five, and no tap.
    @Test func threeFingerDragTakesTheThreeFingerClickAndEveryThreeFingerSwipe() {
        let drag = SystemOption.threeFingerDrag

        #expect(drag.takes(.click(fingers: 3)))
        for direction in Direction.allCases {
            #expect(drag.takes(.swipe(fingers: 3, direction)), "\(direction)")
            #expect(!drag.takes(.swipe(fingers: 4, direction)), "\(direction)")
        }
        #expect(!drag.takes(.click(fingers: 4)))
        #expect(!drag.takes(.tap(fingers: 3, count: 1)))
    }

    /// A drag goes every direction, so an option taking any swipe of a finger count takes that
    /// count's moving hand; Look up takes none.
    @Test func anOptionTakingAnySwipeOfACountTakesThatCountsMove() {
        for option in SystemOption.allCases {
            for fingers in 3...5 {
                let takesASwipe = Direction.allCases.contains { option.takes(.swipe(fingers: fingers, $0)) }
                if takesASwipe { #expect(option.takes(.move(fingers: fingers)), "\(option) on \(fingers)") }
            }
        }
        #expect(SystemOption.threeFingerDrag.takes(.move(fingers: 3)))
        #expect(SystemOption.pagesWithThreeFingers.takes(.move(fingers: 3)))
        #expect(!SystemOption.pagesWithThreeFingers.takes(.move(fingers: 4)))
        #expect(SystemOption.spacesWithThreeFingers.takes(.move(fingers: 5)))
        #expect(!SystemOption.spacesWithFourFingers.takes(.move(fingers: 3)))
        #expect(!SystemOption.lookUp.takes(.move(fingers: 3)))
    }

    /// Five fingers dragging can read as a pinch or a spread, so the two pinch options take the
    /// five-finger move and nothing else.
    @Test(arguments: [SystemOption.apps, .showDesktop])
    func aPinchOptionTakesTheFiveFingerMoveAlone(option: SystemOption) {
        #expect(option.takes(.move(fingers: 5)))
        for fingers in 3...4 {
            #expect(!option.takes(.move(fingers: fingers)), "\(fingers)")
        }
        for fingers in 3...5 {
            for direction in Direction.allCases {
                #expect(!option.takes(.swipe(fingers: fingers, direction)), "\(fingers) \(direction)")
            }
            #expect(!option.takes(.click(fingers: fingers)))
            #expect(!option.takes(.tap(fingers: fingers, count: 1)))
        }
        #expect(option.location == .moreGestures)
    }

    /// Each link opens the tab or page the option sits on, by an anchor macOS answers to.
    @Test func eachOptionsLinkOpensWhereItSits() {
        let prefix = "x-apple.systempreferences:"
        #expect(SystemOption.lookUp.location.url.absoluteString == prefix + "com.apple.preference.trackpad?PointAndClick")
        #expect(SystemOption.spacesWithThreeFingers.location.url.absoluteString == prefix + "com.apple.preference.trackpad?MoreGestures")
        #expect(SystemOption.threeFingerDrag.location.url.absoluteString == prefix + "com.apple.preference.universalaccess?PointerControl")
    }
}
