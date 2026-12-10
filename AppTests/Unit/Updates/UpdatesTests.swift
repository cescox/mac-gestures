import Foundation
import Testing

/// What `Updates` decides: the one switch, and when a downloaded update installs.
@MainActor
@Suite struct UpdatesTests {
    // MARK: - The switch

    @Test func theChoiceIsOwedUntilThePersonAnswers() {
        let parts = Parts(isAutomatic: nil)

        #expect(parts.updates.isChoiceOwed)
        #expect(!parts.updates.isAutomatic)

        parts.updates.isAutomatic = false

        #expect(!parts.updates.isChoiceOwed)
        #expect(parts.updater.isAutomatic == false)
    }

    @Test(arguments: [true, false])
    func theSwitchReadsAndWritesTheUpdater(isOn: Bool) {
        let parts = Parts(isAutomatic: isOn)

        #expect(parts.updates.isAutomatic == isOn)

        parts.updates.isAutomatic = !isOn

        #expect(parts.updater.isAutomatic == !isOn)
    }

    @Test func checkingAsksTheUpdater() {
        let parts = Parts()

        parts.updates.check()

        #expect(parts.updater.checks == 1)
    }

    /// Mirrored, so General shows a check the moment it ends, scheduled or asked for.
    @Test func theLastCheckFollowsTheUpdater() {
        let earlier = Date(timeIntervalSince1970: 1_000)
        let parts = Parts(lastCheck: earlier)
        #expect(parts.updates.lastCheck == earlier)

        let now = Date(timeIntervalSince1970: 2_000)
        parts.updater.finishCheck(at: now)

        #expect(parts.updates.lastCheck == now)
    }

    @Test func aCheckNeverMadeHasNoDate() {
        #expect(Parts().updates.lastCheck == nil)
    }

    // MARK: - Installing

    @Test func aDownloadedUpdateWaitsUntilNobodyIsUsingTheMac() async {
        let parts = Parts()
        parts.updater.download()

        parts.secondsIdle = Updates.idleBeforeInstalling - 1
        await parts.clock.fire()
        #expect(parts.updater.installs == 0)

        parts.secondsIdle = Updates.idleBeforeInstalling
        await parts.clock.fire()
        #expect(parts.updater.installs == 1)
        #expect(parts.clock.seconds == nil)
    }

    @Test func anOpenWindowHoldsTheInstallation() async {
        let parts = Parts()
        parts.updater.download()
        parts.secondsIdle = Updates.idleBeforeInstalling
        parts.isInUse = true

        await parts.clock.fire()
        #expect(parts.updater.installs == 0)

        parts.isInUse = false
        await parts.clock.fire()
        #expect(parts.updater.installs == 1)
    }

    /// Sparkle installs what it has downloaded at quit whatever the switch says, and checks nothing
    /// until then, so waiting for quit would only keep Check Now off for longer.
    @Test func anUpdateAlreadyDownloadedStillInstallsAfterSwitchingOff() async {
        let parts = Parts()
        parts.updater.download()
        parts.secondsIdle = Updates.idleBeforeInstalling

        parts.updates.isAutomatic = false
        await parts.clock.fire()

        #expect(parts.updater.installs == 1)
    }

    // MARK: - Where the app is

    @Test(arguments: [true, false])
    func anAppThatCannotBeReplacedNeedsMoving(canReplace: Bool) {
        let parts = Parts()
        parts.updater.canReplaceApp = canReplace

        #expect(parts.updates.needsMoving == !canReplace)
    }

    /// Sparkle would only answer with the same advice General already shows.
    @Test(arguments: [(true, true, true), (false, true, false), (true, false, false)])
    func aCheckStartsOnlyWhereItCanReplaceTheApp(canCheck: Bool, canReplace: Bool, starts: Bool) {
        let parts = Parts()
        parts.updater.canCheck = canCheck
        parts.updater.canReplaceApp = canReplace

        #expect(parts.updates.canCheck == starts)
    }
}

/// An `Updates` over a stand-in updater, a clock and an idle time the test sets.
@MainActor
private final class Parts {
    let updater: UpdaterStandIn
    let clock = HandWoundClock()
    var secondsIdle: TimeInterval = 0
    var isInUse = false
    private(set) var updates: Updates!

    init(isAutomatic: Bool? = true, lastCheck: Date? = nil) {
        updater = UpdaterStandIn(isAutomatic: isAutomatic)
        updater.lastCheck = lastCheck
        updates = Updates(
            updater: updater, clock: clock,
            secondsIdle: { [unowned self] in secondsIdle },
            isInUse: { [unowned self] in isInUse })
    }
}
