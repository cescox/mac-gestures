import Testing

/// Which choice of an option's row other than Off frees a gesture of a given finger count,
/// pinned per option because the sheet offers whatever the option answers.
@Suite struct SystemOptionCopyTests {
    private static let isPaneReadable = SystemSettings.trackpadName("GNAME_MISSIONCONTROL") != nil

    /// macOS has renamed these, so the pane's word is used wherever it can be read.
    @Test(.enabled(if: isPaneReadable)) func renamedOptionsAreNamedAsThisMacsPaneNamesThem() {
        #expect(SystemOption.spacesWithFourFingers.name == SystemSettings.trackpadName("GNAME_DASHBOARD"))
        #expect(SystemOption.apps.name == SystemSettings.trackpadName("GNAME_LAUNCHPAD"))
    }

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
}
