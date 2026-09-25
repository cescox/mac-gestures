import Foundation
import Testing

@testable import Trackpads

/// The rule, fed phases by hand with no tap opened; what the verdicts hold is asserted through what
/// the next event answers and whether the tap is wanted.
@Suite struct EventFilterTests {
    private static let afterTheBeginning: [ScrollPhase] = [.scrolling, .scrolling, .scrollEnded]
    private static let scroll: [ScrollPhase] = [.scrollBegan] + afterTheBeginning
    private static let momentum: [ScrollPhase] = [.momentumBegan, .momentum, .momentumEnded]

    @Test func aScrollThatBeginsUnderAClaimedCountIsDroppedWholeMomentumIncluded() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let beginning = verdicts.drops(.scrollBegan, claimed: true)
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: false)

        #expect(beginning)
        #expect(rest.allSatisfy { $0 })
    }

    @Test func aScrollThatBeginsUnderAnUnclaimedCountPassesWholeEvenIfAThirdFingerLands() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let beginning = verdicts.drops(.scrollBegan, claimed: false)
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: true)

        #expect(!beginning)
        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aChangeToTheClaimedCountsReachesTheNextScrollNotTheOneUnderWay() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let first = [verdicts.drops(.scrollBegan, claimed: false)]
            + verdicts.drops(Self.afterTheBeginning, claimed: true)
        let second = [verdicts.drops(.scrollBegan, claimed: true)]
            + verdicts.drops(Self.afterTheBeginning, claimed: false)
        let third = verdicts.drops(Self.scroll, claimed: false)

        #expect(first.allSatisfy { !$0 })
        #expect(second.allSatisfy { $0 })
        #expect(third.allSatisfy { !$0 })
    }

    @Test func momentumAfterAPassedScrollPassesAndTheNextScrollIsJudgedAfresh() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let passed = verdicts.drops(Self.scroll + Self.momentum, claimed: false)
        let dropped = verdicts.drops(Self.scroll, claimed: true)

        #expect(passed.allSatisfy { !$0 })
        #expect(dropped.allSatisfy { $0 })
    }

    /// The app was shown that beginning, so it is shown the end too and is not left holding a
    /// scroll it was told had begun.
    @Test func aScrollIsJudgedAgainAtItsBeganOnceEveryFingerHasLanded() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: false)
        let scroll = verdicts.drops(Self.scroll, claimed: true)
        let momentum = verdicts.drops(Self.momentum, claimed: true)

        #expect(!mayBegin)
        #expect(scroll == [true, true, true, false])
        #expect(momentum.allSatisfy { $0 })
    }

    /// An end on its own would be a scroll the app never heard start.
    @Test func aScrollDroppedFromItsFirstEventIsDroppedToItsEnd() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: true)
        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(mayBegin)
        #expect(scroll.allSatisfy { $0 })
    }

    @Test func momentumKeepsItsOwnVerdictWhenTheNextStrokeBeginsUnderIt() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let scroll = verdicts.drops(Self.scroll, claimed: true)
        let momentumBegan = verdicts.drops(.momentumBegan, claimed: true)
        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: false)
        let momentumStillRunning = verdicts.drops([.momentum, .momentum, .momentumEnded], claimed: false)
        let nextScroll = verdicts.drops(Self.scroll + Self.momentum, claimed: true)

        #expect(scroll.allSatisfy { $0 })
        #expect(momentumBegan)
        #expect(!mayBegin)
        #expect(momentumStillRunning.allSatisfy { $0 })
        #expect(nextScroll == [true, true, true, false, true, true, true])
    }

    @Test func aTouchThatComesToNothingNeitherFreesTheMomentumNorTheMomentumResumedAfterIt() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        _ = verdicts.drops(Self.scroll, claimed: true)
        _ = verdicts.drops(.momentumBegan, claimed: true)
        _ = verdicts.drops([.scrollMayBegin, .scrollEnded], claimed: false)
        let interrupted = verdicts.drops([.momentum, .momentumEnded], claimed: false)
        let resumed = verdicts.drops(Self.momentum, claimed: false)

        #expect(interrupted.allSatisfy { $0 })
        #expect(resumed.allSatisfy { $0 })
    }

    @Test func anEventWithNoPhasePassesWhateverIsOnTheGlass() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        let wheel = verdicts.drops(.none, claimed: true)

        #expect(!wheel)
    }

    /// Momentum arriving first passes: a glide it rejoins mid-way belongs to a stroke it never saw.
    @Test func aReenabledTapJudgesTheScrollAfreshAtTheEventItRejoins() {
        // Shown, and the tap on because a third finger has landed since.
        var takenAtTheRejoin = EventFilter.Verdicts(claimed: [3])
        _ = takenAtTheRejoin.drops(.scrollBegan, claimed: false)
        _ = takenAtTheRejoin.drops(.scrolling, claimed: true)
        var shownAtTheRejoin = EventFilter.Verdicts(claimed: [3])
        _ = shownAtTheRejoin.drops(.scrollBegan, claimed: true)
        var coasting = EventFilter.Verdicts(claimed: [3])
        _ = coasting.drops(Self.scroll, claimed: true)

        takenAtTheRejoin.tapReenabled()
        shownAtTheRejoin.tapReenabled()
        coasting.tapReenabled()
        let taken = takenAtTheRejoin.drops([.scrolling, .scrollEnded], claimed: true)
        let shown = shownAtTheRejoin.drops([.scrolling, .scrollEnded], claimed: false)
        let momentum = coasting.drops(Self.momentum, claimed: true)

        #expect(taken == [true, true])
        #expect(shown == [false, false])
        #expect(momentum.allSatisfy { !$0 })
    }

    // MARK: - Watching only while it can matter

    @Test func nothingClaimedWantsNoTapWhateverIsDown() {
        var verdicts = EventFilter.Verdicts()

        verdicts.touchesDown = 3

        #expect(!verdicts.wantsTheTap)
    }

    @Test func aClaimedCountWantsTheTapOnlyWhileItIsDown() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        verdicts.touchesDown = 2
        let underTwo = verdicts.wantsTheTap
        verdicts.touchesDown = 3

        #expect(!underTwo)
        #expect(verdicts.wantsTheTap)
    }

    @Test func claimingTheCountAlreadyDownWantsTheTapAtOnce() {
        var verdicts = EventFilter.Verdicts()
        verdicts.touchesDown = 3

        verdicts.claimed = [3]

        #expect(verdicts.wantsTheTap)
    }

    @Test func aTakenScrollIsHeldUntilTheNextScrollMovesThePage() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        _ = verdicts.drops(Self.scroll, claimed: true)
        verdicts.touchesDown = 0
        let betweenStrokeAndMomentum = verdicts.wantsTheTap
        _ = verdicts.drops(Self.momentum, claimed: false)
        // macOS may resume the momentum after a touch that comes to nothing, so it is still held.
        let afterTheMomentum = verdicts.wantsTheTap
        _ = verdicts.drops([.scrollMayBegin, .scrolling], claimed: false)

        #expect(betweenStrokeAndMomentum)
        #expect(afterTheMomentum)
        #expect(!verdicts.wantsTheTap)
    }

    @Test func aShownScrollTakesNothing() {
        var verdicts = EventFilter.Verdicts(claimed: [3])

        _ = verdicts.drops(Self.scroll + Self.momentum, claimed: false)

        #expect(!verdicts.wantsTheTap)
    }

    /// Every scroll event while the tap is off reaches the app and none reaches this, so a scroll
    /// rejoined later has been the app's from its beginning.
    @Test func aTapSwitchedOffRejoinsTheScrollUnderWayAsTheApps() {
        var verdicts = EventFilter.Verdicts(claimed: [3])
        verdicts.touchesDown = 3

        verdicts.touchesDown = 0
        let rejoined = verdicts.drops([.scrolling, .scrollEnded], claimed: true)

        #expect(rejoined == [false, false])
    }

    @Test func aScrollUnderWayWhileTheTapWasOffStaysTheApps() {
        var verdicts = EventFilter.Verdicts.unwatched(claimed: [3])

        let rest = verdicts.drops([.scrolling, .scrolling, .scrollEnded], claimed: true)

        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aScrollWhoseMayBeginWentPastIsTakenAndItsEndShown() {
        var verdicts = EventFilter.Verdicts.unwatched(claimed: [3])

        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(scroll == [true, true, true, false])
    }

    @Test func aScrollSeenFromItsMayBeginIsTakenWhole() {
        var verdicts = EventFilter.Verdicts.unwatched(claimed: [3])

        let scroll = verdicts.drops([.scrollMayBegin] + Self.scroll, claimed: true)

        #expect(scroll.allSatisfy { $0 })
    }
}

@Suite @MainActor struct EventFilterTapTests {
    @Test func stoppingForgetsTheGlassAndKeepsTheClaimedCounts() {
        let filter = EventFilter()
        filter.claimed = [3]
        filter.touchesDown = 3

        filter.stop()
        let afterTheStop = filter.verdicts.wantsTheTap
        filter.touchesDown = 3

        #expect(!afterTheStop)
        #expect(filter.verdicts.wantsTheTap)
    }
}

extension EventFilter.Verdicts {
    fileprivate mutating func drops(_ phase: ScrollPhase, claimed: Bool) -> Bool {
        touchesDown = claimed ? 3 : 2
        return drops(phase)
    }

    fileprivate mutating func drops(_ phases: [ScrollPhase], claimed: Bool) -> [Bool] {
        phases.map { drops($0, claimed: claimed) }
    }
}
