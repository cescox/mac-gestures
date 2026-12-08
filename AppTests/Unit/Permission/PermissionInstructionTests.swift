import Testing

/// Which instruction the person is at, from macOS's answer and the sheet on screen, and how the
/// tracker holds what it shows while one sheet gives way to the next.
@Suite struct PermissionInstructionTests {
    @Test func withNoSheetTheFirstInstructionIsOpen() {
        #expect(PermissionInstruction(answer: .missing, sheet: nil) == .add)
    }

    @Test func theSheetOfThreeButtonsOpensTheSecond() {
        #expect(PermissionInstruction(answer: .missing, sheet: .overrideChoice) == .override)
    }

    @Test(arguments: [SystemSettingsSheet.warnings, .confirmation])
    func theWarningsAndTouchIDOpenTheThird(sheet: SystemSettingsSheet) {
        #expect(PermissionInstruction(answer: .missing, sheet: sheet) == .confirm)
    }

    /// macOS writes the limited permission as Choose Apps is pressed, seconds before the app reads it.
    @Test func choosingAppsAsksForTheAppToBeRemoved() {
        #expect(PermissionInstruction(answer: .missing, sheet: .chosenApps) == .remove)
    }

    @Test(arguments: [nil, SystemSettingsSheet.overrideChoice, .confirmation])
    func aPermissionLimitedToChosenAppsAsksForTheAppToBeRemoved(sheet: SystemSettingsSheet?) {
        #expect(PermissionInstruction(answer: .chosenAppsOnly, sheet: sheet) == .remove)
    }

    /// Every instruction stays listed, so a sheet a later macOS draws differently costs nothing but focus.
    @Test func anUnknownSheetOpensNone() {
        #expect(PermissionInstruction(answer: .missing, sheet: .unknown) == nil)
    }

    // MARK: - Holding what is shown

    @Test func anInstructionSeenOnceIsNotShown() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: nil)

        let shown = tracker.see(answer: .missing, sheet: .overrideChoice)

        #expect(!shown)
        #expect(tracker.instruction == .add)
    }

    @Test func anInstructionSeenTwiceInARowIsShown() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: nil)

        _ = tracker.see(answer: .missing, sheet: .overrideChoice)
        let shown = tracker.see(answer: .missing, sheet: .overrideChoice)

        #expect(shown)
        #expect(tracker.instruction == .override)
    }

    /// One sheet giving way to the next leaves the pane bare for an instant.
    @Test func anInterruptedInstructionStartsCountingAgain() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: nil)

        _ = tracker.see(answer: .missing, sheet: .overrideChoice)
        _ = tracker.see(answer: .missing, sheet: .unknown)
        let shown = tracker.see(answer: .missing, sheet: .overrideChoice)

        #expect(!shown)
    }

    /// Cancel leaves the pane bare with nothing given.
    @Test func backToTheFirstInstructionOnlyOnceThePaneHasStayedBare() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: .overrideChoice)

        let early = (0..<3).map { _ in tracker.see(answer: .missing, sheet: nil) }
        let fourth = tracker.see(answer: .missing, sheet: nil)

        #expect(early == [false, false, false])
        #expect(fourth)
        #expect(tracker.instruction == .add)
    }

    /// Choose Apps closes its sheet, and macOS writes its answer a few looks later, the pane bare
    /// meanwhile, before the list of chosen apps opens.
    @Test func choosingAppsNeverShowsTheFirstInstruction() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: .overrideChoice)
        let looks: [PermissionAnswer] = [
            .missing, .missing, .missing, .chosenAppsOnly, .chosenAppsOnly,
        ]

        let shown = looks.compactMap { answer in
            tracker.see(answer: answer, sheet: nil) ? tracker.instruction : nil
        }

        #expect(shown == [.remove])
    }

    @Test func theInstructionShownIsNotShownAgain() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: nil)

        _ = tracker.see(answer: .missing, sheet: nil)
        let shown = tracker.see(answer: .missing, sheet: nil)

        #expect(!shown)
    }

    // MARK: - When macOS's answer is read

    @Test(arguments: [nil, SystemSettingsSheet.warnings])
    func aSheetComingOrGoingIsRead(sheet: SystemSettingsSheet?) {
        let tracker = PermissionInstruction.Tracker(answer: .missing, sheet: .overrideChoice)

        #expect(tracker.needsRead(answer: .missing, sheet: sheet))
    }

    @Test func theSameSheetIsNotRead() {
        let tracker = PermissionInstruction.Tracker(answer: .missing, sheet: .overrideChoice)

        #expect(!tracker.needsRead(answer: .missing, sheet: .overrideChoice))
    }

    /// Only macOS's answer tells Choose Apps, which writes it late, from Cancel.
    @Test func aBarePaneIsReadOnEveryLookUntilTheFirstInstructionShows() {
        var tracker = PermissionInstruction.Tracker(answer: .missing, sheet: .overrideChoice)

        let reads = (0..<5).map { _ in
            let needsRead = tracker.needsRead(answer: .missing, sheet: nil)
            _ = tracker.see(answer: .missing, sheet: nil)
            return needsRead
        }

        #expect(reads == [true, true, true, true, false])
    }
}
