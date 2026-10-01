import enum Recognition.Direction
import enum Recognition.Gesture
import Testing

/// What each option takes, which choice of its row other than Off frees a gesture, and where it is
/// changed.
@Suite struct SystemOptionTests {
    @Test(arguments: 3...5)
    func lookUpAndPagesAnswerTheirChoiceForAnyCount(fingers: Int) {
        #expect(SystemOption.lookUp.otherChoice(freeing: fingers) == "Force Click with One Finger")
        #expect(SystemOption.pagesWithThreeFingers.otherChoice(freeing: fingers) == "Scroll Left or Right with Two Fingers")
    }

    /// Above three fingers only Off frees the gesture.
    @Test func theThreeFingerSwipeOptionsAnswerFourFingersForThreeAlone() {
        let fourFingerChoices: [SystemOption: String] = [
            .spacesWithThreeFingers: "Swipe Left or Right with Four Fingers",
            .missionControlWithThreeFingers: "Swipe Up with Four Fingers",
            .appExposeWithThreeFingers: "Swipe Down with Four Fingers",
        ]
        for (option, choice) in fourFingerChoices {
            #expect(option.otherChoice(freeing: 3) == choice)
            for fingers in 4...5 {
                #expect(option.otherChoice(freeing: fingers) == nil, "\(option) on \(fingers)")
            }
        }
    }

    /// Three fingers moving drag what is under the pointer, so no tap and nothing of four or five.
    @Test func threeFingerDragTakesTheThreeFingerClickAndEveryThreeFingerSwipe() {
        let drag = SystemOption.threeFingerDrag

        #expect(drag.takes(.click(fingers: 3)))
        for direction in Direction.allCases {
            #expect(drag.takes(.swipe(fingers: 3, direction)), "\(direction)")
            #expect(!drag.takes(.swipe(fingers: 4, direction)), "\(direction)")
        }
        #expect(!drag.takes(.click(fingers: 4)))
        #expect(!drag.takes(.taps(fingers: 3, count: 1)))
    }

    /// Every other choice frees the click, so none is offered singly: the sheet says "anything
    /// but".
    @Test(arguments: 3...5)
    func threeFingerDragAnswersNoSingleChoice(fingers: Int) {
        #expect(SystemOption.threeFingerDrag.otherChoice(freeing: fingers) == nil)
    }

    @Test(arguments: 3...5)
    func theFourFingerSwipeOptionsAnswerNothingButOff(fingers: Int) {
        for option in [SystemOption.spacesWithFourFingers, .missionControlWithFourFingers, .appExposeWithFourFingers] {
            #expect(option.otherChoice(freeing: fingers) == nil, "\(option) on \(fingers)")
        }
    }

    /// Each link opens the tab or page the option sits on, by an anchor macOS answers to.
    @Test func eachOptionsLinkOpensWhereItSits() {
        let prefix = "x-apple.systempreferences:"
        #expect(SystemOption.lookUp.location.url.absoluteString == prefix + "com.apple.preference.trackpad?PointAndClick")
        #expect(SystemOption.spacesWithThreeFingers.location.url.absoluteString == prefix + "com.apple.preference.trackpad?MoreGestures")
        #expect(SystemOption.threeFingerDrag.location.url.absoluteString == prefix + "com.apple.preference.universalaccess?PointerControl")
    }
}
