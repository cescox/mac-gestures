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

    @Test func switchingOffDropsAWaitingInstallation() async {
        let parts = Parts()
        parts.updater.download()
        parts.secondsIdle = Updates.idleBeforeInstalling

        parts.updates.isAutomatic = false
        await parts.clock.fire()

        #expect(parts.updater.installs == 0)
        #expect(parts.clock.seconds == nil)
    }

    // MARK: - Where the app is

    @Test(arguments: [true, false])
    func anAppThatCannotBeReplacedNeedsMoving(canReplace: Bool) {
        let parts = Parts()
        parts.updater.canReplaceApp = canReplace

        #expect(parts.updates.needsMoving == !canReplace)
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

    init(isAutomatic: Bool? = true) {
        updater = UpdaterStandIn(isAutomatic: isAutomatic)
        updates = Updates(
            updater: updater, clock: clock,
            secondsIdle: { [unowned self] in secondsIdle },
            isInUse: { [unowned self] in isInUse })
    }
}
