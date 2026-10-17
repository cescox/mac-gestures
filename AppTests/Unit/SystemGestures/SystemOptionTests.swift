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

    /// Each link opens the tab or page the option sits on, by an anchor macOS answers to.
    @Test func eachOptionsLinkOpensWhereItSits() {
        let prefix = "x-apple.systempreferences:"
        #expect(SystemOption.lookUp.location.url.absoluteString == prefix + "com.apple.preference.trackpad?PointAndClick")
        #expect(SystemOption.spacesWithThreeFingers.location.url.absoluteString == prefix + "com.apple.preference.trackpad?MoreGestures")
        #expect(SystemOption.threeFingerDrag.location.url.absoluteString == prefix + "com.apple.preference.universalaccess?PointerControl")
    }
}
