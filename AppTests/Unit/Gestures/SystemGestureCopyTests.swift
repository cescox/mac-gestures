import Foundation
import Testing

/// What the sheet says per macOS option and per page, pinned as two rules: the instruction must
/// free the gesture on the page it is read from, and must name every setting that has to move.
/// A choice other than Off is read from `otherChoice`, never spelled again here.
@Suite struct SystemGestureCopyTests {
    /// The two options that share a key and a finger count, per count: the pane moves each pair
    /// together.
    private static let pairs: [(SystemOption, SystemOption)] = [
        (.missionControlWithThreeFingers, .appExposeWithThreeFingers),
        (.missionControlWithFourFingers, .appExposeWithFourFingers),
    ]

    private func copy(
        _ option: SystemOption, on fingers: Int, with partner: SystemOption? = nil, bound: String? = nil
    ) -> SystemGestureCopy {
        SystemGestureCopy(option: option, fingers: fingers, partner: partner, bound: bound)
    }

    /// Three Finger Drag is not in the Trackpad pane, so the path goes through Accessibility. What
    /// is bound is kept, like any other.
    @Test func threeFingerDragIsSentToAccessibilityNotTheTrackpadPane() {
        let drag = copy(.threeFingerDrag, on: 3, bound: "Middle Click")

        #expect(drag.steps[0].text.contains("Accessibility › Pointer Control"))
        #expect(!drag.steps[0].text.contains("Trackpad ›"))
        #expect(drag.steps[0].text.contains("Trackpad Options"))
        #expect(drag.steps[1].text.contains("Use trackpad for dragging"))
        #expect(drag.steps[1].text.contains("Dragging style"))
        #expect(drag.steps[1].text.contains("Three Finger Drag"))
        #expect(drag.waiting?.contains("Middle Click") == true)
        // One sheet for the click and every swipe: its words cover both, whichever row opened it.
        #expect(drag.title.contains("clicks and swipes"))
        #expect(drag.why.contains("click or swipe"))
    }

    /// Every swipe option takes its finger count and every count above it, so on the Four and Five
    /// Fingers pages the other count frees nothing: the instruction is Off alone.
    @Test(arguments: [4, 5])
    func onMoreFingersThanTheChoiceOnlyOffIsOffered(fingers: Int) {
        let swipeOptions = SystemOption.allCases.filter {
            $0 != .lookUp && $0 != .pagesWithThreeFingers && $0 != .threeFingerDrag
        }
        let alone = swipeOptions.map { copy($0, on: fingers) }
        let together = Self.pairs.flatMap { [copy($0, on: fingers, with: $1), copy($1, on: fingers, with: $0)] }
        for copy in alone + together {
            #expect(!copy.steps[1].text.contains(", or "), "on \(fingers): \(copy.steps[1])")
            #expect(copy.why.contains("three") && copy.why.contains("four"), "on \(fingers): \(copy.why)")
        }
    }

    /// On the Three Fingers page the four-finger choice does free the swipe, and is offered.
    @Test func onThreeFingersTheFourFingerChoiceIsOffered() throws {
        let spaces = copy(.spacesWithThreeFingers, on: 3)
        let spacesChoice = try #require(SystemOption.spacesWithThreeFingers.otherChoice(freeing: 3))
        #expect(spaces.steps[1].text.contains("or set it to \(spacesChoice)"))
        #expect(spaces.why.contains("four- and five-finger swipes instead"))
        let pair = copy(.missionControlWithThreeFingers, on: 3, with: .appExposeWithThreeFingers)
        #expect(pair.steps[1].text.contains("or set one of them to four fingers"))
        #expect(pair.why.contains("four- and five-finger swipes instead"))
        let alone = copy(.appExposeWithThreeFingers, on: 3)
        let aloneChoice = try #require(SystemOption.appExposeWithThreeFingers.otherChoice(freeing: 3))
        #expect(alone.steps[1].text == "Turn off “App Exposé”, or set it to \(aloneChoice).")
        #expect(alone.why.contains("four- and five-finger swipes instead"))
    }

    /// Mission Control and App Exposé share one key and one choice of fingers, so the sheet for
    /// either names both while both are on.
    @Test func theVerticalPairOnTogetherIsNamedAndInstructedTogether() {
        for (option, partner) in Self.pairs {
            let copy = copy(option, on: 4, with: partner)
            #expect(copy.steps[1].text.contains("Mission Control") && copy.steps[1].text.contains("App Exposé"))
            #expect(copy.steps[1].text.hasPrefix("Turn off both"))
            #expect(copy.why.hasPrefix("They share one choice"))
        }
    }

    /// Naming a setting already off would send the person to check it.
    @Test func oneOfTheVerticalPairOnAloneIsNamedAlone() {
        let missionControl = copy(.missionControlWithFourFingers, on: 5)
        #expect(missionControl.steps[1].text == "Turn off “Mission Control”.")
        #expect(!missionControl.why.contains("App Exposé") && !missionControl.why.contains("They"))
        let appExpose = copy(.appExposeWithThreeFingers, on: 4)
        #expect(appExpose.steps[1].text == "Turn off “App Exposé”.")
    }

    /// The two three-finger choices of *Swipe between pages* write the same value, so the sheet
    /// says the count and names neither.
    @Test func swipeBetweenPagesClaimsNoChoiceItCannotTellApart() throws {
        let copy = copy(.pagesWithThreeFingers, on: 3)
        #expect(copy.why == "It is set to swipe with three fingers.")
        #expect(copy.steps[1].text.contains(try #require(SystemOption.pagesWithThreeFingers.otherChoice(freeing: 3))))
    }

    /// Look up takes every tap count and no swipe, so its sheet speaks of taps as a whole, never of
    /// the row's own count.
    @Test func lookUpSpeaksOfTaps() throws {
        let fromADoubleTap = copy(.lookUp, on: 3)
        #expect(fromADoubleTap.title == "macOS is using three-finger taps")
        #expect(fromADoubleTap.leadIn == "To use them in \(Bundle.main.name):")
        #expect(fromADoubleTap.steps[1].text.contains(try #require(SystemOption.lookUp.otherChoice(freeing: 3))))
        #expect(fromADoubleTap.why.contains("first tap"))
    }

    /// The row cannot show what is bound under a note, so the sheet names it by the row's own name.
    @Test func whatIsBoundIsNamedAndSaidToWait() {
        #expect(copy(.spacesWithFourFingers, on: 5).waiting == nil)
        let waiting = copy(.spacesWithFourFingers, on: 5, bound: "Middle Click").waiting
        #expect(waiting == "“Middle Click” stays bound to it and runs again once macOS lets it go.")
    }

    /// Bold marks only what the person has to find in the pane; the quotes around a setting's name
    /// are the app's and stay plain.
    @Test func whatIsFoundInThePaneIsBoldAndNothingElseIs() throws {
        let steps = copy(.lookUp, on: 3).steps
        let choice = try #require(SystemOption.lookUp.otherChoice(freeing: 3))
        #expect(steps[0].bold == ["Point & Click"])
        #expect(steps[1].bold == ["Look up & data detectors", choice])
        #expect(steps[1].text == "Turn off “Look up & data detectors”, or set it to \(choice).")
        let pair = copy(.missionControlWithThreeFingers, on: 3, with: .appExposeWithThreeFingers).steps
        #expect(pair[1].bold == ["Mission Control", "App Exposé"])
    }

    @Test func stepOneNamesTheTab() {
        #expect(copy(.lookUp, on: 3).steps[0].text == "Open System Settings › Trackpad › Point & Click.")
        #expect(copy(.spacesWithFourFingers, on: 5).steps[0].text == "Open System Settings › Trackpad › More Gestures.")
    }
}

private extension AttributedString {
    var text: String { String(characters) }
    /// The bold runs, in order.
    var bold: [String] {
        runs.compactMap { run in
            run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true ? String(self[run.range].characters) : nil
        }
    }
}
