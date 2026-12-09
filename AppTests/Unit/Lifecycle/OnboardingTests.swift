import Foundation
import struct Recognition.Gesture
import Testing

/// Onboarding's decisions, read the way its window reads them; asking macOS and fronting are
/// counted.
@MainActor
@Suite struct OnboardingTests {
    private static let somethingChosen = Action.launch(.webAddress(URL(string: "https://example.com")!))

    // MARK: - Which steps

    /// No steps is no onboarding, rather than an empty window.
    @Test(arguments: [
        (false, true, true, [Onboarding.Step.welcome, .permission, .firstGesture, .finish]),
        (false, true, false, [.welcome, .permission, .firstGesture, .finish]),
        (false, false, true, [.permission]),
        // Somebody who switched the app off is not interrupted about a permission nothing needs.
        (false, false, false, nil),
        (true, true, true, [.welcome, .firstGesture, .finish]),
        (true, true, false, [.welcome, .firstGesture, .finish]),
        (true, false, true, nil),
        (true, false, false, nil),
    ] as [(Bool, Bool, Bool, [Onboarding.Step]?)])
    func theStepsFollowWhatTheLaunchNeeds(
        allowed: Bool, owed: Bool, isOn: Bool, steps: [Onboarding.Step]?
    ) {
        let app = AppParts(allowed: allowed, isOn: isOn)
        defer { app.remove() }
        if !owed { app.finishOnboarding() }

        let onboarding = app.owedOnboarding()

        #expect(onboarding?.steps == steps)
        #expect(onboarding?.step == steps?.first)
        #expect(!app.assembly.permission.isWaiting)
    }

    @Test(arguments: [
        (false, [Onboarding.Step.welcome, .permission, .finish]),
        (true, [.welcome, .finish]),
    ])
    func middleClickBoundDropsOnlyTheOffer(allowed: Bool, steps: [Onboarding.Step]) throws {
        let app = AppParts(allowed: allowed)
        defer { app.remove() }
        app.bindMiddleClick(fingers: 3)

        #expect(try #require(app.owedOnboarding()).steps == steps)
    }

    @Test func anEndedOnboardingStaysEnded() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()

        try await app.answer(true)

        #expect(onboarding.step == nil)
    }

    @Test func middleClickOnAnyGestureSkipsTheOffer() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.tap(fingers: 4, count: 2)] = .middleClick

        #expect(try #require(app.owedOnboarding()).steps == [.welcome, .finish])
    }

    @Test(arguments: [3, 4])
    func aTakenTapIsNeverOffered(fingers: Int) throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.tap(fingers: fingers, count: 1)] = Self.somethingChosen

        #expect(try #require(app.owedOnboarding()).steps == [.welcome, .finish])
    }

    // MARK: - Updates

    /// Somebody who set up a version without updates is asked once, in a step of its own, after
    /// the permission.
    @Test(arguments: [
        (true, [Onboarding.Step.updates]),
        (false, [.permission, .updates]),
    ])
    func anUnansweredUpdateChoiceIsAskedAfterSetUp(allowed: Bool, steps: [Onboarding.Step]) throws {
        let app = AppParts(allowed: allowed, automaticUpdates: nil)
        defer { app.remove() }
        app.finishOnboarding()

        #expect(try #require(app.owedOnboarding()).steps == steps)
    }

    /// On the last step, beside Open at Login, rather than a step of its own.
    @Test func aFirstLaunchAsksAboutUpdatesOnTheLastStep() throws {
        let app = AppParts(allowed: true, automaticUpdates: nil)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        #expect(onboarding.steps == [.welcome, .firstGesture, .finish])
        #expect(onboarding.isUpdateChoiceOwed)
    }

    @Test func anAnsweredUpdateChoiceIsNotAskedAgain() throws {
        let app = AppParts(allowed: true, automaticUpdates: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        #expect(!onboarding.isUpdateChoiceOwed)
        _ = onboarding.finish()
        #expect(app.updater.isAutomatic == false)
    }

    @Test(arguments: [true, false])
    func finishingRecordsTheUpdateChoiceOfferedOn(isOn: Bool) throws {
        let app = AppParts(allowed: true, automaticUpdates: nil)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        #expect(onboarding.updatesAutomatically)

        onboarding.updatesAutomatically = isOn
        #expect(app.updater.isAutomatic == nil)
        _ = onboarding.finish()

        #expect(app.updater.isAutomatic == isOn)
    }

    @Test(arguments: [true, false])
    func movingOnRecordsTheUpdateChoiceOfferedOn(isOn: Bool) throws {
        let app = AppParts(allowed: true, automaticUpdates: nil)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())
        #expect(onboarding.updatesAutomatically)

        onboarding.updatesAutomatically = isOn
        #expect(app.updater.isAutomatic == nil)
        onboarding.next()

        #expect(app.updater.isAutomatic == isOn)
        #expect(onboarding.step == nil)
    }

    @Test func goingBackOrClosingLeavesTheUpdateChoiceOwed() throws {
        let app = AppParts(allowed: false, automaticUpdates: nil)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()
        #expect(onboarding.step == .updates)

        onboarding.updatesAutomatically = false
        onboarding.back()

        #expect(app.updates.isChoiceOwed)
        #expect(try #require(app.owedOnboarding()).steps.last == .updates)
    }

    @Test func onboardingIsOwedUntilItIsFinished() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        #expect(try #require(app.owedOnboarding()).isOwed)

        app.finishOnboarding()

        #expect(try !#require(app.owedOnboarding()).isOwed)
    }

    // MARK: - The permission arriving

    @Test func theGrantEndsALonePermissionStepAndBringsTheAppToTheFront() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())

        try await app.answer(true)

        #expect(onboarding.step == nil)
        #expect(app.broughtToFront == 1)
    }

    @Test func theGrantMovesAFirstLaunchOnToTheFirstGesture() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()

        try await app.answer(true)

        #expect(onboarding.step == .firstGesture)
        #expect(app.broughtToFront == 1)
    }

    @Test func theGrantBringsTheAppToTheFrontOnlyOnce() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()

        try await app.answer(true)
        try await app.answer(false)
        try await app.answer(true)

        #expect(onboarding.step == .firstGesture)
        #expect(app.broughtToFront == 1)
    }

    /// Somebody who chose Not Now has moved on; a later grant is no reason to pull them back.
    @Test func aGrantAfterSetUpLaterBringsNothingToTheFront() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()
        onboarding.next()

        try await app.answer(true)

        #expect(onboarding.step == .firstGesture)
        #expect(app.broughtToFront == 0)
    }

    /// The welcome is left alone: the grant moves only the step that asked for it.
    @Test func aGrantDuringTheWelcomeLeavesItShowing() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        try await app.answer(true)

        #expect(onboarding.step == .welcome)
        #expect(app.broughtToFront == 0)
    }

    /// A permission granted before its step comes up has nothing left to ask, either way through.
    @Test func aPermissionAlreadyGrantedIsPassedOver() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        try await app.answer(true)

        onboarding.next()
        #expect(onboarding.step == .firstGesture)

        onboarding.back()
        #expect(onboarding.step == .welcome)
    }

    // MARK: - Moving through the steps

    @Test func notNowEndsALonePermissionStep() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())

        onboarding.next()

        #expect(onboarding.step == nil)
    }

    @Test func notNowMovesAFirstLaunchOnToTheFirstGesture() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()

        onboarding.next()

        #expect(onboarding.step == .firstGesture)
    }

    @Test func backReturnsToTheStepBeforeAndStopsAtTheFirst() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        #expect(!onboarding.hasStepBefore)
        onboarding.next()
        onboarding.askForPermission()
        #expect(onboarding.hasStepBefore)

        onboarding.back()
        #expect(onboarding.step == .welcome)
        #expect(!app.assembly.permission.isWaiting)

        onboarding.back()
        #expect(onboarding.step == .welcome)
    }

    @Test func askingForThePermissionAsksMacOSAndWaits() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.askForPermission()

        #expect(app.assembly.permission.isWaiting)
        #expect(await eventually { app.permissionSwitch.asks == 1 })
    }

    /// Not Now is a no for now to whichever ask is out.
    @Test func notNowEndsAWaitAskedFromTheMenu() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()
        app.permissionSwitch.permission.ask()
        #expect(app.assembly.permission.isWaiting)

        onboarding.next()

        #expect(!app.assembly.permission.isWaiting)
    }

    /// Only the permission step's buttons answer an ask.
    @Test func otherStepsLeaveAWaitAlone() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        app.permissionSwitch.permission.ask()

        onboarding.next()

        #expect(onboarding.step == .permission)
        #expect(app.assembly.permission.isWaiting)
    }

    @Test func theGrantEndsTheWait() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()
        onboarding.askForPermission()

        try await app.answer(true)

        #expect(!app.assembly.permission.isWaiting)
    }

    // MARK: - The first gesture

    /// Middle click is where the step starts, not what it binds: the tap takes whatever is picked,
    /// and the step names it back.
    @Test func addGivesTheOfferedTapTheActionPicked() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        let copy = try #require(OfferedActions.offer(id: "copy")?.action)

        onboarding.add(copy)

        #expect(app.boundActions[.tap(fingers: 3, count: 1)] == copy)
        #expect(onboarding.addedAction == copy)
        #expect(onboarding.isFirstGestureAdded)
    }

    @Test func addBindsATapOfThreeFingers() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        #expect(onboarding.offeredFingers == 3)

        onboarding.add(.middleClick)

        #expect(app.boundActions[.tap(fingers: 3, count: 1)] == .middleClick)
        #expect(onboarding.isFirstGestureAdded)
    }

    /// The step says what was added, with the permission or without: with it the tap is tried
    /// there, without it the step says it works once allowed.
    @Test(arguments: [true, false])
    func addStaysOnTheStep(allowed: Bool) throws {
        let app = AppParts(allowed: allowed)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        while onboarding.step != .firstGesture { onboarding.next() }
        #expect(!onboarding.isFirstGestureAdded)

        onboarding.add(.middleClick)

        #expect(onboarding.step == .firstGesture)
        #expect(onboarding.addedAction == .middleClick)
    }

    @Test func addBindsATapOfFourFingersWhileLookUpOwnsThree() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        try await app.lookUpTakesThreeFingers()
        let onboarding = try #require(app.owedOnboarding())
        #expect(onboarding.offeredFingers == 4)

        onboarding.add(.middleClick)

        #expect(app.boundActions[.tap(fingers: 4, count: 1)] == .middleClick)
        #expect(app.boundActions[.tap(fingers: 3, count: 1)] == nil)
    }

    @Test func theOfferedFingerCountFollowsLookUp() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        try await app.lookUpTakesThreeFingers()
        #expect(onboarding.offeredFingers == 4)

        app.lookUpLetsGo()
        #expect(await eventually { onboarding.offeredFingers == 3 })
    }

    /// Once added, the count is the one bound, which Look up arriving later does not move.
    @Test func anAddedActionKeepsItsFingerCount() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.add(.middleClick)

        try await app.lookUpTakesThreeFingers()

        #expect(onboarding.offeredFingers == 3)
    }

    @Test func notNowMovesOnAndBindsNothing() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.next()

        onboarding.next()

        #expect(onboarding.step == .finish)
        #expect(OfferedGestures.all.allSatisfy { app.boundActions[$0] == nil })
    }

    // MARK: - Finishing

    @Test(arguments: [3, 4])
    func finishRecordsOnboardingAsDoneAndAnswersTheFirstGesturesFingerCount(fingers: Int) async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        if fingers == 4 { try await app.lookUpTakesThreeFingers() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.add(.middleClick)

        #expect(onboarding.finish() == fingers)

        #expect(onboarding.step == nil)
        #expect(app.owedOnboarding() == nil)
    }

    @Test func finishWithNothingBoundAnswersThreeFingers() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        #expect(onboarding.finish() == 3)
    }

    @Test func anOnboardingNeverFinishedStaysOwed() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        try #require(app.owedOnboarding()).add(.middleClick)

        let next = try #require(app.owedOnboarding())

        #expect(next.isOwed)
        #expect(next.steps == [.welcome, .finish])
    }
}

/// What the tests here do to the app's objects, in the words onboarding's decisions are about.
private extension AppParts {
    func finishOnboarding() {
        domains.app.defaults.set(true, forKey: "hasFinishedOnboarding")
    }

    func bindMiddleClick(fingers: Int) {
        boundActions[.tap(fingers: fingers, count: 1)] = .middleClick
    }

    func lookUpTakesThreeFingers() async throws {
        domains.turnOn(.lookUp)
        let tap = Gesture.tap(fingers: 3, count: 1)
        try #require(await eventually { self.assembly.systemOptions.owner(of: tap) != nil })
    }

    func lookUpLetsGo() {
        domains.trackpad.defaults.removeObject(forKey: SystemOption.lookUp.key)
    }

    func answer(_ allowed: Bool) async throws {
        await permissionSwitch.move(to: allowed)
    }
}
