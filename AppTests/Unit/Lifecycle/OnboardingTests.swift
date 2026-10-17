import Foundation
import struct Recognition.Gesture
import Testing

/// Onboarding's decisions, read the way the sheet reads them; asking macOS and fronting are
/// counted.
@MainActor
@Suite struct OnboardingTests {
    private static let somethingChosen = Action.launch(.webAddress(URL(string: "https://example.com")!))

    // MARK: - Which steps

    /// No steps is no onboarding, rather than an empty sheet.
    @Test(arguments: [
        (false, true, true, [Onboarding.Step.permission, .middleClick, .finish]),
        (false, true, false, [.permission, .middleClick, .finish]),
        (false, false, true, [.permission]),
        // Somebody who switched the app off is not interrupted about a permission nothing needs.
        (false, false, false, nil),
        (true, true, true, [.middleClick, .finish]),
        (true, true, false, [.middleClick, .finish]),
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
        #expect(onboarding?.isWaiting != true)
    }

    @Test(arguments: [
        (false, [Onboarding.Step.permission, .finish]),
        (true, [.finish]),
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
        onboarding.setUpLater()

        try await app.answer(true)

        #expect(onboarding.step == nil)
    }

    @Test func middleClickOnAnyGestureSkipsTheOffer() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.tap(fingers: 4, count: 2)] = .middleClick

        #expect(try #require(app.owedOnboarding()).steps == [.finish])
    }

    @Test(arguments: [3, 4])
    func aTakenTapIsNeverOfferedMiddleClick(fingers: Int) throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.tap(fingers: fingers, count: 1)] = Self.somethingChosen

        #expect(try #require(app.owedOnboarding()).steps == [.finish])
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

    @Test func theGrantMovesAFirstLaunchOnToMiddleClick() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        try await app.answer(true)

        #expect(onboarding.step == .middleClick)
        #expect(app.broughtToFront == 1)
    }

    @Test func theGrantBringsTheAppToTheFrontOnlyOnce() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        try await app.answer(true)
        try await app.answer(false)
        try await app.answer(true)

        #expect(onboarding.step == .middleClick)
        #expect(app.broughtToFront == 1)
    }

    /// Somebody who chose Set Up Later has moved on; a later grant is no reason to pull them back.
    @Test func aGrantAfterSetUpLaterBringsNothingToTheFront() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.setUpLater()

        try await app.answer(true)

        #expect(onboarding.step == .middleClick)
        #expect(app.broughtToFront == 0)
    }

    // MARK: - The permission step's buttons

    @Test func setUpLaterEndsALonePermissionStep() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        app.finishOnboarding()
        let onboarding = try #require(app.owedOnboarding())

        onboarding.setUpLater()

        #expect(onboarding.step == nil)
    }

    @Test func setUpLaterMovesAFirstLaunchOnToMiddleClick() throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.setUpLater()

        #expect(onboarding.step == .middleClick)
    }

    @Test func askingForThePermissionAsksMacOSAndWaits() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.askForPermission()

        #expect(onboarding.isWaiting)
        #expect(await eventually { app.permissionSwitch.requests == 1 })
    }

    @Test func theGrantEndsTheWait() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.askForPermission()

        try await app.answer(true)

        #expect(!onboarding.isWaiting)
    }

    // MARK: - Middle click

    @Test func addMiddleClickBindsATapOfThreeFingers() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        #expect(!onboarding.isLookUpOnThreeFingers)
        #expect(onboarding.middleClickFingers == 3)

        onboarding.addMiddleClick()

        #expect(app.boundActions[.tap(fingers: 3, count: 1)] == .middleClick)
        #expect(onboarding.step == .finish)
    }

    @Test func addMiddleClickBindsATapOfFourFingersWhileLookUpOwnsThree() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        try await app.lookUpTakesThreeFingers()
        let onboarding = try #require(app.owedOnboarding())
        #expect(onboarding.isLookUpOnThreeFingers)
        #expect(onboarding.middleClickFingers == 4)

        onboarding.addMiddleClick()

        #expect(app.boundActions[.tap(fingers: 4, count: 1)] == .middleClick)
        #expect(app.boundActions[.tap(fingers: 3, count: 1)] == nil)
    }

    @Test func theOfferedFingerCountFollowsLookUp() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        try await app.lookUpTakesThreeFingers()
        #expect(onboarding.middleClickFingers == 4)

        app.lookUpLetsGo()
        #expect(await eventually { onboarding.middleClickFingers == 3 })
    }

    @Test func skipMovesOnAndBindsNothing() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.skip()

        #expect(onboarding.step == .finish)
        #expect(OfferedGestures.all.allSatisfy { app.boundActions[$0] == nil })
    }

    // MARK: - The ending

    @Test(arguments: [3, 4])
    func middleClickAddedEndsReadyOnItsFingerCount(fingers: Int) async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        if fingers == 4 { try await app.lookUpTakesThreeFingers() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.addMiddleClick()

        #expect(onboarding.ending == .readyWithMiddleClick(fingers: fingers))
    }

    @Test func skippingEndsReadyWithNothingRunning() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())

        onboarding.skip()

        #expect(onboarding.ending == .readyWithNothingRunning)
    }

    @Test func middleClickOnThreeFingersThatLookUpTookEndsWithheld() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.bindMiddleClick(fingers: 3)
        let onboarding = try #require(app.owedOnboarding())

        try await app.lookUpTakesThreeFingers()

        #expect(onboarding.ending == .middleClickWithheld)
    }

    @Test func gesturesAlreadyChosenEndReadyWithThem() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.swipe(fingers: 3, .down)] = .middleClick
        app.boundActions[.swipe(fingers: 3, .left)] = Self.somethingChosen

        #expect(try #require(app.owedOnboarding()).ending == .readyWithGesturesChosen)
    }

    @Test func gesturesChosenThatNoneRunEndReadyWithNothingRunning() async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.tap(fingers: 3, count: 1)] = Self.somethingChosen
        app.boundActions[.tap(fingers: 4, count: 2)] = Self.somethingChosen
        app.settingsStore.settings.recognition.isMultiTapOn = false
        try await app.lookUpTakesThreeFingers()

        #expect(try #require(app.owedOnboarding()).ending == .readyWithNothingRunning)
    }

    @Test func middleClickAddedBesideAChosenGestureEndsReadyWithThem() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        app.boundActions[.swipe(fingers: 4, .up)] = Self.somethingChosen
        let onboarding = try #require(app.owedOnboarding())

        onboarding.addMiddleClick()

        #expect(onboarding.ending == .readyWithGesturesChosen)
    }

    @Test(arguments: [false, true])
    func aMissingPermissionEndsWithTheOneThingLeft(addsMiddleClick: Bool) throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.setUpLater()

        if addsMiddleClick { onboarding.addMiddleClick() } else { onboarding.skip() }

        #expect(onboarding.ending == .permissionMissing)
    }

    // MARK: - Finishing

    @Test(arguments: [3, 4])
    func finishRecordsOnboardingAsDoneAndAnswersMiddleClicksFingerCount(fingers: Int) async throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        if fingers == 4 { try await app.lookUpTakesThreeFingers() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.addMiddleClick()

        #expect(onboarding.finish() == fingers)

        #expect(onboarding.step == nil)
        #expect(app.owedOnboarding() == nil)
    }

    @Test func finishWithNothingBoundAnswersThreeFingers() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        onboarding.skip()

        #expect(onboarding.finish() == 3)
    }

    @Test func anOnboardingNeverFinishedStaysOwed() throws {
        let app = AppParts(allowed: true)
        defer { app.remove() }
        try #require(app.owedOnboarding()).addMiddleClick()

        let next = try #require(app.owedOnboarding())

        #expect(next.isOwed)
        #expect(next.steps == [.finish])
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
