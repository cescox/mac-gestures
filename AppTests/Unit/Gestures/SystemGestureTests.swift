import Testing

/// Which choice of an option's row, other than Off, frees a gesture of a given finger count.
@Suite struct SystemGestureTests {
    @Test(arguments: 3...5)
    func lookUpAndPagesAnswerTheirChoiceForAnyCount(fingers: Int) {
        #expect(SystemGesture.lookUp.otherChoice(freeing: fingers) == "Force Click with One Finger")
        #expect(SystemGesture.pagesWithThreeFingers.otherChoice(freeing: fingers) == "Scroll Left or Right with Two Fingers")
    }

    /// Above three fingers only Off frees the gesture.
    @Test func theThreeFingerSwipeOptionsAnswerFourFingersForThreeAlone() {
        let fourFingerChoices: [SystemGesture: String] = [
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

    @Test(arguments: 3...5)
    func theFourFingerSwipeOptionsAnswerNothingButOff(fingers: Int) {
        for option in [SystemGesture.spacesWithFourFingers, .missionControlWithFourFingers, .appExposeWithFourFingers] {
            #expect(option.otherChoice(freeing: fingers) == nil, "\(option) on \(fingers)")
        }
    }
}
