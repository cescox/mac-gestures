import CoreGraphics
import Foundation
import Testing

import Recognition

@testable import Trackpads

/// The rule, fed phases by hand with no tap opened; what the verdicts hold is asserted through what
/// the next event answers and whether the tap is wanted.
@Suite struct EventFilterTests {
    private static let afterTheBeginning: [ScrollPhase] = [.scrolling, .scrolling, .scrollEnded]
    private static let scroll: [ScrollPhase] = [.scrollBegan] + afterTheBeginning
    private static let momentum: [ScrollPhase] = [.momentumBegan, .momentum, .momentumEnded]

    @Test func aScrollThatBeginsUnderAClaimedCountIsDroppedWholeMomentumIncluded() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let beginning = verdicts.drops(.scrollBegan, claimed: true)
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: false)

        #expect(beginning)
        #expect(rest.allSatisfy { $0 })
    }

    @Test func aScrollThatBeginsUnderAnUnclaimedCountPassesWholeEvenIfAThirdFingerLands() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let beginning = verdicts.drops(.scrollBegan, claimed: false)
        let rest = verdicts.drops(Self.afterTheBeginning + Self.momentum, claimed: true)

        #expect(!beginning)
        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aChangeToTheClaimedCountsReachesTheNextScrollNotTheOneUnderWay() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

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
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let passed = verdicts.drops(Self.scroll + Self.momentum, claimed: false)
        let dropped = verdicts.drops(Self.scroll, claimed: true)

        #expect(passed.allSatisfy { !$0 })
        #expect(dropped.allSatisfy { $0 })
    }

    /// The app was shown that beginning, so it is shown the end too and is not left holding a
    /// scroll it was told had begun.
    @Test func aScrollIsJudgedAgainAtItsBeganOnceEveryFingerHasLanded() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: false)
        let scroll = verdicts.drops(Self.scroll, claimed: true)
        let momentum = verdicts.drops(Self.momentum, claimed: true)

        #expect(!mayBegin)
        #expect(scroll == [true, true, true, false])
        #expect(momentum.allSatisfy { $0 })
    }

    /// An end on its own would be a scroll the app never heard start.
    @Test func aScrollDroppedFromItsFirstEventIsDroppedToItsEnd() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let mayBegin = verdicts.drops(.scrollMayBegin, claimed: true)
        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(mayBegin)
        #expect(scroll.allSatisfy { $0 })
    }

    @Test func momentumKeepsItsOwnVerdictWhenTheNextStrokeBeginsUnderIt() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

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
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        _ = verdicts.drops(Self.scroll, claimed: true)
        _ = verdicts.drops(.momentumBegan, claimed: true)
        _ = verdicts.drops([.scrollMayBegin, .scrollEnded], claimed: false)
        let interrupted = verdicts.drops([.momentum, .momentumEnded], claimed: false)
        let resumed = verdicts.drops(Self.momentum, claimed: false)

        #expect(interrupted.allSatisfy { $0 })
        #expect(resumed.allSatisfy { $0 })
    }

    @Test func anEventWithNoPhasePassesWhateverIsOnTheGlass() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        let wheel = verdicts.drops(.none, claimed: true)

        #expect(!wheel)
    }

    /// Momentum arriving first passes: a glide it rejoins mid-way belongs to a stroke it never saw.
    @Test func aReenabledTapJudgesTheScrollAfreshAtTheEventItRejoins() {
        // Shown, and the tap on because a third finger has landed since.
        var takenAtTheRejoin = EventFilter.Verdicts(claims: Claims(scrolls: [3]))
        _ = takenAtTheRejoin.drops(.scrollBegan, claimed: false)
        _ = takenAtTheRejoin.drops(.scrolling, claimed: true)
        var shownAtTheRejoin = EventFilter.Verdicts(claims: Claims(scrolls: [3]))
        _ = shownAtTheRejoin.drops(.scrollBegan, claimed: true)
        var coasting = EventFilter.Verdicts(claims: Claims(scrolls: [3]))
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

        verdicts.fingersDown = 3

        #expect(!verdicts.wantsTheTap)
    }

    @Test(arguments: [Claims(scrolls: [3]), Claims(presses: [3])])
    func aClaimedCountWantsTheTapOnlyWhileItIsDown(_ claims: Claims) {
        var verdicts = EventFilter.Verdicts(claims: claims)

        verdicts.fingersDown = 2
        let underTwo = verdicts.wantsTheTap
        verdicts.fingersDown = 3

        #expect(!underTwo)
        #expect(verdicts.wantsTheTap)
    }

    @Test func claimingTheCountAlreadyDownWantsTheTapAtOnce() {
        var verdicts = EventFilter.Verdicts()
        verdicts.fingersDown = 3

        verdicts.claims.scrolls = [3]

        #expect(verdicts.wantsTheTap)
    }

    @Test func aTakenScrollIsHeldUntilTheNextScrollMovesThePage() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        _ = verdicts.drops(Self.scroll, claimed: true)
        verdicts.fingersDown = 0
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
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))

        _ = verdicts.drops(Self.scroll + Self.momentum, claimed: false)

        #expect(!verdicts.wantsTheTap)
    }

    /// Every scroll event while the tap is off reaches the app and none reaches this, so a scroll
    /// rejoined later has been the app's from its beginning.
    @Test func aTapSwitchedOffRejoinsTheScrollUnderWayAsTheApps() {
        var verdicts = EventFilter.Verdicts(claims: Claims(scrolls: [3]))
        verdicts.fingersDown = 3

        verdicts.fingersDown = 0
        let rejoined = verdicts.drops([.scrolling, .scrollEnded], claimed: true)

        #expect(rejoined == [false, false])
    }

    @Test func aScrollUnderWayWhileTheTapWasOffStaysTheApps() {
        var verdicts = EventFilter.Verdicts.unwatched(claims: Claims(scrolls: [3]))

        let rest = verdicts.drops([.scrolling, .scrolling, .scrollEnded], claimed: true)

        #expect(rest.allSatisfy { !$0 })
    }

    @Test func aScrollWhoseMayBeginWentPastIsTakenAndItsEndShown() {
        var verdicts = EventFilter.Verdicts.unwatched(claims: Claims(scrolls: [3]))

        let scroll = verdicts.drops(Self.scroll, claimed: true)

        #expect(scroll == [true, true, true, false])
    }

    @Test func aScrollSeenFromItsMayBeginIsTakenWhole() {
        var verdicts = EventFilter.Verdicts.unwatched(claims: Claims(scrolls: [3]))

        let scroll = verdicts.drops([.scrollMayBegin] + Self.scroll, claimed: true)

        #expect(scroll.allSatisfy { $0 })
    }
}

/// The count is read when the button goes down and never again.
@Suite struct EventFilterPressTests {
    @Test func aPressPassesWhenNoCountIsClaimed() {
        var verdicts = EventFilter.Verdicts()

        let press = verdicts.drops([.down, .dragged, .up], fingers: 3)

        #expect(press == [false, false, false])
        #expect(!verdicts.wantsTheTap)
    }

    @Test func aPressUnderAClaimedCountIsTakenWholeAndTheNextIsJudgedAfresh() {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        let taken = verdicts.drops([.down, .dragged, .up], fingers: 3)
        let next = verdicts.drops([.down, .up], fingers: 2)

        #expect(taken == [true, true, true])
        #expect(next == [false, false])
    }

    @Test(arguments: [4, 5])
    func aPressUnderAnUnclaimedCountPasses(_ fingers: Int) {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        let press = verdicts.drops([.down, .up], fingers: fingers)

        #expect(press == [false, false])
    }

    @Test func aFingerLiftingBeforeTheReleaseDoesNotLetTheReleaseThrough() {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        let press = verdicts.drops(.down, fingers: 3)
        let release = verdicts.drops(.up, fingers: 0)

        #expect(press)
        #expect(release)
    }

    /// An app handed a release it saw no press for is left holding a stray event.
    @Test func clearingTheBindingRestoresTheNextPressAndNeverTheOneUnderWay() {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        let press = verdicts.drops(.down, fingers: 3)
        verdicts.claims.presses = []
        let release = verdicts.drops(.up, fingers: 3)
        let next = verdicts.drops([.down, .up], fingers: 3)

        #expect(press)
        #expect(release)
        #expect(next == [false, false])
    }

    @Test func bindingMidPressLeavesThePressUnderWayTheApps() {
        var verdicts = EventFilter.Verdicts()

        let press = verdicts.drops(.down, fingers: 3)
        verdicts.claims.presses = [3]
        let release = verdicts.drops(.up, fingers: 3)

        #expect(!press)
        #expect(!release)
    }

    @Test func aScrollClaimTakesNoPressAndAPressClaimTakesNoScroll() {
        var scrolling = EventFilter.Verdicts(claims: Claims(scrolls: [3]))
        var pressing = EventFilter.Verdicts(claims: Claims(presses: [3]))

        let press = scrolling.drops(.down, fingers: 3)
        pressing.fingersDown = 3
        let scroll = pressing.drops(.scrollBegan)

        #expect(!press)
        #expect(!scroll)
    }

    // MARK: - Watching only while it can matter

    @Test func aTakenPressHoldsTheTapUntilItsRelease() {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        _ = verdicts.drops(.down, fingers: 3)
        verdicts.fingersDown = 0
        let afterTheFingers = verdicts.wantsTheTap
        _ = verdicts.drops(.up, fingers: 0)

        #expect(afterTheFingers)
        #expect(!verdicts.wantsTheTap)
    }

    @Test func aReenabledTapForgetsThePressUnderWay() {
        var verdicts = EventFilter.Verdicts(claims: Claims(presses: [3]))

        _ = verdicts.drops(.down, fingers: 3)
        verdicts.tapReenabled()
        let release = verdicts.drops(.up, fingers: 3)

        #expect(!release)
    }
}

@Suite @MainActor struct EventFilterTapTests {

    @Test func stoppingForgetsTheGlassAndKeepsTheClaims() {
        let filter = EventFilter { _, _ in }
        let claims = Claims(scrolls: [3], presses: [4])
        filter.claims = claims
        filter.fingersDown = 3

        filter.stop()
        let afterTheStop = filter.verdicts.wantsTheTap
        filter.fingersDown = 3

        #expect(!afterTheStop)
        #expect(filter.claims == claims)
        #expect(filter.verdicts.wantsTheTap)
    }

    /// The button is macOS's verdict, never a finger count: a press under a claimed count that
    /// passed for its button would run the click and a secondary click. Its owner is told once on
    /// the way down and once on the way up, never for drags or a press let through.
    @Test(arguments: [
        (CGMouseButton.left, [CGEventType.leftMouseDown, .leftMouseDragged, .leftMouseUp]),
        (.right, [.rightMouseDown, .rightMouseDragged, .rightMouseUp]),
    ])
    func aPressUnderAClaimedCountIsTakenOnEitherButton(
        _ button: CGMouseButton, _ press: [CGEventType]
    ) throws {
        var told: [TrackpadEvent] = []
        let filter = EventFilter { said, _ in told.append(said) }
        filter.claims = Claims(presses: [3])
        let events = try press.map { type in
            try #require(CGEvent(
                mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero,
                mouseButton: button))
        }
        func drops(_ event: CGEvent) -> Bool {
            filter.drops(event)
        }

        filter.fingersDown = 3
        let taken = events.map(drops)
        filter.fingersDown = 2
        let passed = events.map(drops)

        #expect(taken == [true, true, true])
        #expect(passed == [false, false, false])
        #expect(told.map(Self.kind) == ["pressed", "released"])
    }

    private static func kind(_ said: TrackpadEvent) -> String {
        switch said {
        case .pressed: "pressed"
        case .released: "released"
        default: "\(said)"
        }
    }

    /// A click the app posts in macOS's place arrives while the fingers are still down.
    @Test func aClickTheAppPostedPassesUnderAClaimedCount() throws {
        var told: [TrackpadEvent] = []
        let filter = EventFilter { said, _ in told.append(said) }
        filter.claims = Claims(presses: [3])
        filter.fingersDown = 3
        let events = try [CGEventType.leftMouseDown, .leftMouseUp].map(Self.event)
        for event in events { event.markPostedByTheApp() }

        #expect(events.map(filter.drops) == [false, false])
        #expect(told.isEmpty)
    }

    @Test func aTakenPressIsToldWithWhatTheEventStates() throws {
        var told: [Press] = []
        let filter = EventFilter { said, _ in
            if case let .pressed(press) = said { told.append(press) }
        }
        filter.claims = Claims(presses: [3])
        filter.fingersDown = 3
        let event = try Self.event(.leftMouseDown)
        event.setIntegerValueField(.mouseEventClickState, value: 2)

        _ = filter.drops(event)

        #expect(told.map(\.button) == [0])
        #expect(told.map(\.clicks) == [2])
    }

    private static func event(_ type: CGEventType) throws -> CGEvent {
        try #require(CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: .left))
    }
}

extension EventFilter.Verdicts {
    fileprivate mutating func drops(_ phase: ScrollPhase, claimed: Bool) -> Bool {
        fingersDown = claimed ? 3 : 2
        return drops(phase)
    }

    fileprivate mutating func drops(_ phases: [ScrollPhase], claimed: Bool) -> [Bool] {
        phases.map { drops($0, claimed: claimed) }
    }
}

extension EventFilter.Verdicts {
    fileprivate mutating func drops(_ press: PressPhase, fingers: Int) -> Bool {
        fingersDown = fingers
        return drops(press)
    }

    fileprivate mutating func drops(_ presses: [PressPhase], fingers: Int) -> [Bool] {
        presses.map { drops($0, fingers: fingers) }
    }
}
