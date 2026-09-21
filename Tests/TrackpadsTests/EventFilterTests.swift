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
        var verdicts = EventFilter.Verdicts()

        let beginning = verdicts.drops(.scrollBegan, claimed: { true })
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: false)

        #expect(beginning)
        #expect(rest.allSatisfy { $0 })
    }

    @Test func aScrollThatBeginsUnderAnUnclaimedCountPassesWholeEvenIfAThirdFingerLands() {
        var verdicts = EventFilter.Verdicts()

        let beginning = verdicts.drops(.scrollBegan, claimed: { false })
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: true)

        #expect(!beginning)
        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aChangeToTheClaimedCountsReachesTheNextScrollNotTheOneUnderWay() {
        var verdicts = EventFilter.Verdicts()

        let first = [verdicts.drops(.scrollBegan, claimed: { false })]
            + verdicts.drops(Self.afterTheBeginning, claimed: true)
        let second = [verdicts.drops(.scrollBegan, claimed: { true })]
            + verdicts.drops(Self.afterTheBeginning, claimed: false)
        let third = verdicts.drops(Self.scroll, claimed: false)

        #expect(first.allSatisfy { !$0 })
        #expect(second.allSatisfy { $0 })
        #expect(third.allSatisfy { !$0 })
    }

    @Test func momentumAfterAPassedScrollPassesAndTheNextScrollIsJudgedAfresh() {
        var verdicts = EventFilter.Verdicts()

        let passed = verdicts.drops(Self.scroll + Self.momentum, claimed: false)
        let dropped = verdicts.drops(Self.scroll, claimed: true)

        #expect(passed.allSatisfy { !$0 })
        #expect(dropped.allSatisfy { $0 })
    }

    /// The app was shown that beginning, so it is shown the end too and is not left holding a
    /// scroll it was told had begun.
    @Test func aScrollIsJudgedAgainAtItsBeganOnceEveryFingerHasLanded() {
        var verdicts = EventFilter.Verdicts()

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: { false })
        let scroll = verdicts.drops(Self.scroll, claimed: true)
        let momentum = verdicts.drops(Self.momentum, claimed: true)

        #expect(!mayBegin)
        #expect(scroll == [true, true, true, false])
        #expect(momentum.allSatisfy { $0 })
    }

    /// An end on its own would be a scroll the app never heard start.
    @Test func aScrollDroppedFromItsFirstEventIsDroppedToItsEnd() {
        var verdicts = EventFilter.Verdicts()

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: { true })
        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(mayBegin)
        #expect(scroll.allSatisfy { $0 })
    }

    @Test func momentumKeepsItsOwnVerdictWhenTheNextStrokeBeginsUnderIt() {
        var verdicts = EventFilter.Verdicts()

        let scroll = verdicts.drops(Self.scroll, claimed: true)
        let momentumBegan = verdicts.drops(.momentumBegan, claimed: { true })
        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: { false })
        let momentumStillRunning = verdicts.drops([.momentum, .momentum, .momentumEnded], claimed: false)
        let nextScroll = verdicts.drops(Self.scroll + Self.momentum, claimed: true)

        #expect(scroll.allSatisfy { $0 })
        #expect(momentumBegan)
        #expect(!mayBegin)
        #expect(momentumStillRunning.allSatisfy { $0 })
        #expect(nextScroll == [true, true, true, false, true, true, true])
    }

    @Test func aTouchThatComesToNothingNeitherFreesTheMomentumNorTheMomentumResumedAfterIt() {
        var verdicts = EventFilter.Verdicts()

        _ = verdicts.drops(Self.scroll, claimed: true)
        _ = verdicts.drops(.momentumBegan, claimed: { true })
        _ = verdicts.drops([.scrollMayBegin, .scrollEnded], claimed: false)
        let interrupted = verdicts.drops([.momentum, .momentumEnded], claimed: false)
        let resumed = verdicts.drops(Self.momentum, claimed: false)

        #expect(interrupted.allSatisfy { $0 })
        #expect(resumed.allSatisfy { $0 })
    }

    @Test func anEventWithNoPhasePassesWhateverIsOnTheGlass() {
        var verdicts = EventFilter.Verdicts()

        let wheel = verdicts.drops(.none, claimed: { true })

        #expect(!wheel)
    }

    /// Momentum arriving first passes: a glide it rejoins mid-way belongs to a stroke it never saw.
    @Test func aReenabledTapJudgesTheScrollAfreshAtTheEventItRejoins() {
        var takenAtTheRejoin = EventFilter.Verdicts()
        var shownAtTheRejoin = EventFilter.Verdicts()
        var coasting = EventFilter.Verdicts()

        let taken = takenAtTheRejoin.drops([.scrolling, .scrollEnded], claimed: true)
        let shown = shownAtTheRejoin.drops([.scrolling, .scrollEnded], claimed: false)
        let momentum = coasting.drops(Self.momentum, claimed: true)

        #expect(taken == [true, true])
        #expect(shown == [false, false])
        #expect(momentum.allSatisfy { !$0 })
    }

    /// Asked at a beginning and at a rejoin, never on every event under a flick.
    @Test func theClaimedAnswerIsAskedAtABeginningAndAtARejoinAndNowhereElse() {
        var verdicts = EventFilter.Verdicts()
        let events: [(phase: ScrollPhase, asked: Bool)] = [
            (.scrolling, asked: true), (.scrolling, asked: false), (.scrollEnded, asked: false),
            (.scrollMayBegin, asked: true), (.scrollBegan, asked: true),
            (.scrolling, asked: false), (.scrollEnded, asked: false),
            (.momentumBegan, asked: false), (.momentum, asked: false), (.momentumEnded, asked: false),
            (.none, asked: false),
        ]

        for (index, event) in events.enumerated() {
            var asked = 0
            _ = verdicts.drops(event.phase, claimed: { asked += 1; return false })
            #expect(asked == (event.asked ? 1 : 0), "event \(index), \(event.phase)")
        }
    }

    // MARK: - Watching only while it can matter

    @Test func aTakenScrollIsHeldUntilTheNextScrollMovesThePage() {
        var verdicts = EventFilter.Verdicts()
        #expect(!verdicts.isTaking)

        _ = verdicts.drops(Self.scroll, claimed: true)
        let betweenStrokeAndMomentum = verdicts.isTaking
        _ = verdicts.drops(Self.momentum, claimed: false)
        // macOS may resume the momentum after a touch that comes to nothing, so it is still held.
        let afterTheMomentum = verdicts.isTaking
        _ = verdicts.drops([.scrollMayBegin, .scrolling], claimed: false)

        #expect(betweenStrokeAndMomentum)
        #expect(afterTheMomentum)
        #expect(!verdicts.isTaking)
    }

    @Test func aShownScrollTakesNothing() {
        var verdicts = EventFilter.Verdicts()

        _ = verdicts.drops(Self.scroll + Self.momentum, claimed: false)

        #expect(!verdicts.isTaking)
    }

    @Test func aScrollUnderWayWhileTheTapWasOffStaysTheApps() {
        var verdicts = EventFilter.Verdicts.unwatched

        let rest = verdicts.drops([.scrolling, .scrolling, .scrollEnded], claimed: true)

        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aScrollWhoseMayBeginWentPastIsTakenAndItsEndShown() {
        var verdicts = EventFilter.Verdicts.unwatched

        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(scroll == [true, true, true, false])
    }

    @Test func aScrollSeenFromItsMayBeginIsTakenWhole() {
        var verdicts = EventFilter.Verdicts.unwatched

        let scroll = verdicts.drops([.scrollMayBegin] + Self.scroll, claimed: true)

        #expect(scroll.allSatisfy { $0 })
    }
}

@Suite @MainActor struct EventFilterTapTests {
    @Test func nothingClaimedWantsNoTapWhateverIsDown() {
        let filter = EventFilter(touchesDown: { 3 })

        #expect(!filter.wantsTheTap)
    }

    @Test func aClaimedCountWantsTheTapOnlyWhileItIsDown() {
        var down = 2
        let filter = EventFilter(touchesDown: { down })
        filter.claimed = [3]

        let underTwo = filter.wantsTheTap
        down = 3

        #expect(!underTwo)
        #expect(filter.wantsTheTap)
    }
}

extension EventFilter.Verdicts {
    fileprivate mutating func drops(_ phases: [ScrollPhase], claimed: Bool) -> [Bool] {
        phases.map { drops($0, claimed: { claimed }) }
    }
}
