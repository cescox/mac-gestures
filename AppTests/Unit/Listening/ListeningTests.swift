import Clocks
import Foundation
import Testing

import Trackpads

/// A sensor that starts only when told it may, and remembers being stopped.
@MainActor
private final class FakeSensor {
    var canStart: Bool
    private(set) var stops = 0

    init(canStart: Bool) {
        self.canStart = canStart
    }

    func start() -> Bool { canStart }
    func stop() { stops += 1 }
}

@MainActor
@Suite struct ListeningTests {
    /// Builds the trio under test and makes the first attempt, as the app does.
    private func listening(
        canStart: Bool, allowed: Bool = true
    ) -> (listening: Listening, sensor: FakeSensor, clock: HandWoundClock, switch: PermissionSwitch) {
        let sensor = FakeSensor(canStart: canStart)
        let retry = HandWoundClock()
        let permission = PermissionSwitch(allowed: allowed)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: retry, isOn: true,
            permission: permission.permission)
        listening.attempt()
        return (listening, sensor, retry, permission)
    }

    private func granted() -> Permission {
        PermissionSwitch(allowed: true).permission
    }

    // MARK: - Starting, and retrying until it can

    @Test func aSourceThatStartsIsListeningAndSchedulesNothing() {
        let (listening, _, retry, _) = listening(canStart: true)

        #expect(listening.isListening)
        #expect(retry.seconds == nil)
    }

    /// The caller starts the tap, which keeps it out until everything a touch fans out to exists.
    @Test func constructingOneDoesNotStartTheSource() {
        let sensor = FakeSensor(canStart: true)

        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isOn: true, permission: granted())

        #expect(!listening.isListening)
    }

    /// Not allowed is never a failed start, so this retry is only for a start that genuinely
    /// failed.
    @Test func aSourceThatCannotStartIsRetried() {
        let (listening, _, retry, _) = listening(canStart: false)

        #expect(!listening.isListening)
        #expect(retry.seconds != nil)
    }

    @Test func aSourceThatStartsOnALaterAttemptIsListening() async {
        let (listening, sensor, retry, _) = listening(canStart: false)

        sensor.canStart = true
        await retry.fire()

        #expect(listening.isListening)
        #expect(retry.seconds == nil)
    }

    @Test func constructingAlreadyOffAttemptsNothing() {
        let sensor = FakeSensor(canStart: true)
        let retry = HandWoundClock()

        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: retry, isOn: false,
            permission: granted())
        listening.attempt()

        #expect(!listening.isListening)
        #expect(retry.seconds == nil)
    }

    // MARK: - The switch, which is off on purpose rather than failing

    @Test func switchingOffStopsTheSource() {
        let (listening, sensor, _, _) = listening(canStart: true)

        listening.switchOff()

        #expect(!listening.isListening)
        #expect(sensor.stops == 1)
    }

    /// Left running, the retry would start the sensor again: off has to mean off.
    @Test func switchingOffWhileRetryingStopsTheRetryToo() async {
        let (listening, sensor, retry, _) = listening(canStart: false)

        listening.switchOff()
        sensor.canStart = true
        await retry.fire()

        #expect(retry.seconds == nil)
        #expect(!listening.isListening)
    }

    /// The menu asks on every opening; on a deliberately-off app that must do nothing, or the menu
    /// is a second on-switch nobody chose.
    @Test func attemptingWhileOffDoesNothing() {
        let (listening, _, retry, _) = listening(canStart: true)
        listening.switchOff()

        listening.attempt()

        #expect(!listening.isListening)
        #expect(retry.seconds == nil)
    }

    @Test func switchingBackOnStartsListeningAgain() {
        let (listening, _, _, _) = listening(canStart: true)
        listening.switchOff()

        listening.switchOn()

        #expect(listening.isListening)
    }

    @Test func switchingOnWhileOnChangesNothing() {
        let (listening, sensor, _, _) = listening(canStart: true)

        listening.switchOn()

        #expect(listening.isListening)
        #expect(sensor.stops == 0)
    }

    @Test func switchingOffWhileOffChangesNothing() {
        let (listening, sensor, _, _) = listening(canStart: true)
        listening.switchOff()

        listening.switchOff()

        #expect(sensor.stops == 1)
    }

    // MARK: - A tap the app may not create

    /// Creating a tap in a process macOS has granted nothing raises the Input Monitoring prompt,
    /// which the app never asks for.
    @Test func anAppThatMayNotStartCreatesNoTap() {
        let (listening, _, _, _) = listening(canStart: true, allowed: false)

        #expect(!listening.isListening)
    }

    /// A refusal is not a failure: a clock would ask every second for something that cannot happen
    /// until somebody moves a switch.
    @Test func aTapThatMayNotStartIsNotRetried() {
        let (_, _, retry, _) = listening(canStart: true, allowed: false)

        #expect(retry.seconds == nil)
    }

    /// Switching the app on calls `attempt`, so it must not create the tap the rule forbids.
    @Test func switchingOnWhileNotAllowedStartsNothing() {
        let sensor = FakeSensor(canStart: true)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isOn: false, permission: PermissionSwitch(allowed: false).permission)

        listening.switchOn()

        #expect(!listening.isListening)
    }

    @Test func aRetryStopsIfThePermissionGoesWhileItIsRunning() async {
        let (listening, _, retry, permission) = listening(canStart: false)
        #expect(retry.seconds != nil)

        await permission.move(to: false)
        await retry.fire()

        #expect(retry.seconds == nil)
        #expect(!listening.isListening)
    }

    @Test func aGrantStartsTheTapThatWasRefused() async {
        let (listening, sensor, _, permission) = listening(canStart: true, allowed: false)

        await permission.move(to: true)

        #expect(await eventually { listening.isListening })
        #expect(sensor.stops == 0, "there was no tap to replace")
    }

    // MARK: - A tap keeps the permission it was created under

    /// A tap keeps the permission it was created under, so hearing of a grant means building a new
    /// one. Revoked and granted again, since a tap can only run under a permission already held.
    @Test func aGrantReplacesTheTap() async {
        let (listening, sensor, _, permission) = listening(canStart: true)

        await permission.move(to: false)
        await permission.move(to: true)

        #expect(await eventually { sensor.stops == 1 })
        #expect(listening.isListening)
    }

    @Test func everyGrantReplacesTheTap() async {
        let (listening, sensor, _, permission) = listening(canStart: true)

        await permission.move(to: false)
        await permission.move(to: true)
        #expect(await eventually { sensor.stops == 1 })
        await permission.move(to: false)
        await permission.move(to: true)

        #expect(await eventually { sensor.stops == 2 })
        #expect(listening.isListening)
    }

    /// The permission is asked on every activation and menu opening; rebuilding the tap on a read
    /// would drop contacts each time.
    @Test func anAnswerThatHasNotMovedReplacesNothing() async throws {
        let (listening, sensor, _, permission) = listening(canStart: true)

        await permission.move(to: true)
        await permission.move(to: true)
        await waitForTheNextTurns()

        #expect(sensor.stops == 0)
        #expect(listening.isListening)
    }

    @Test func aGrantWhileSwitchedOffStartsNothing() async throws {
        let (listening, sensor, _, permission) = listening(canStart: true, allowed: false)
        listening.switchOff()
        let stopsBefore = sensor.stops

        await permission.move(to: true)
        await waitForTheNextTurns()

        #expect(!listening.isListening)
        #expect(sensor.stops == stopsBefore)
    }

    /// A first launch with the permission missing leaves the tap uncreated, so the grant is the
    /// only thing that will ever start it.
    @Test func aGrantStartsATapThatWasNeverAttempted() async {
        let sensor = FakeSensor(canStart: true)
        let permission = PermissionSwitch(allowed: false)
        let listening = Listening(
            start: { sensor.start() }, stop: { sensor.stop() }, clock: HandWoundClock(),
            isOn: true, permission: permission.permission)

        await permission.move(to: true)

        #expect(await eventually { listening.isListening })
        #expect(sensor.stops == 0, "there was no tap to replace")
    }

    @Test func aGrantWhileRetryingReplacesNothing() async throws {
        let (listening, sensor, retry, permission) = listening(canStart: false)

        await permission.move(to: false)
        await permission.move(to: true)
        await waitForTheNextTurns()

        #expect(sensor.stops == 0)
        #expect(retry.seconds != nil)
        #expect(!listening.isListening)
    }

    // MARK: - What the app reports

    @Test(arguments: [
        (isOn: true, allowed: true, canStart: true, state: Listening.State.watching),
        (isOn: true, allowed: true, canStart: false, state: .notStarted),
        (isOn: false, allowed: true, canStart: true, state: .switchedOff),
        (isOn: true, allowed: false, canStart: true, state: .permissionMissing),
        (isOn: false, allowed: false, canStart: true, state: .permissionMissing),
    ])
    func theState(
        _ row: (isOn: Bool, allowed: Bool, canStart: Bool, state: Listening.State)
    ) {
        let listening = Listening(
            start: { row.canStart }, stop: {}, clock: HandWoundClock(), isOn: row.isOn,
            permission: PermissionSwitch(allowed: row.allowed).permission)
        listening.attempt()

        #expect(listening.state == row.state)
    }

    // MARK: - What each state is called

    @Test func switchedOffSaysSo() {
        #expect(Listening.State.switchedOff.name == "Off")
    }

    @Test func watchingSaysWhatTheAppIsDoing() {
        #expect(Listening.State.watching.name == "Watching your trackpad")
    }

    /// The app creates no tap without the permission, so a tap line would report a start never
    /// made.
    @Test func aMissingPermissionNamesThePermissionRatherThanTheTap() {
        #expect(Listening.State.permissionMissing.name == "Not seeing your trackpad")
    }

    /// macOS drops everything the app sends under a grant limited to chosen apps, so the line says
    /// what is missing rather than that the trackpad is unseen.
    @Test func aGrantLimitedToChosenAppsSaysEveryAppIsNeeded() {
        let permission = Permission(
            answer: .chosenAppsOnly, read: { .chosenAppsOnly }, openThePane: {}, askMacOS: {},
            clock: HandWoundClock())
        let listening = Listening(
            start: { true }, stop: {}, clock: HandWoundClock(), isOn: true, permission: permission)

        #expect(listening.state == .permissionMissing)
        #expect(listening.status == "Needs every app, not only the ones you chose")
    }

    @Test func otherwiseTheStatusIsTheStatesName() {
        let listening = Listening(
            start: { true }, stop: {}, clock: HandWoundClock(), isOn: true,
            permission: PermissionSwitch(allowed: false).permission)

        #expect(listening.status == Listening.State.permissionMissing.name)
    }

    @Test func notStartedSaysTheTapDidNotStart() {
        #expect(Listening.State.notStarted.name == "Starting…")
    }
}
