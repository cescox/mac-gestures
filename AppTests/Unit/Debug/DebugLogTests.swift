import Foundation
import Recognition
import Testing
import Trackpads

/// What the log decides to say, read off a collector rather than out of `os_log`.
@Suite @MainActor struct DebugLogTests {
    // MARK: - What is on a trackpad is logged when it changes, and not otherwise

    @Test func contactsTheSameAsLastTimeAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1)], at: 0)
        let after = lines.count
        log.report([Contacts.down(1)], at: 0)

        #expect(lines.count == after)
    }

    @Test func theSameContactsInAnotherOrderAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1), Contacts.down(2)], at: 0)
        let after = lines.count
        log.report([Contacts.down(2), Contacts.down(1)], at: 0)

        #expect(lines.count == after)
    }

    @Test func aContactLandingIsAChangeAndIsLogged() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1)], at: 0)
        let after = lines.count
        log.report([Contacts.down(1), Contacts.down(2)], at: 0)

        #expect(lines.count > after)
    }

    /// The ids match on both sides of a lift, so the compared shape has to carry whether it is
    /// down.
    @Test func aContactLiftingIsAChangeEvenThoughTheIdsMatch() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1)], at: 0)
        let after = lines.count
        log.report([Contacts.lifted(1)], at: 0)

        #expect(lines.count > after)
    }

    @Test func eachTrackpadIsComparedOnlyAgainstItself() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1, on: 1), Contacts.down(2, on: 2)], at: 0)
        let after = lines.count
        log.report([Contacts.down(1, on: 1), Contacts.down(2, on: 2), Contacts.down(3, on: 2)], at: 0)

        #expect(lines.count == after + 1)
        #expect(lines.last?.contains("trackpad 2") == true)
    }

    @Test func theFirstContactsOnATrackpadAnnounceIt() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1, on: 3)], at: 0)

        #expect(lines.contains { $0.contains("trackpad 3 first seen") })
    }

    @Test func aSecondReportFromTheSameTrackpadDoesNotAnnounceItAgain() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1, on: 3)], at: 0)
        log.report([Contacts.down(1, on: 3), Contacts.down(2, on: 3)], at: 0)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    /// A tap lifted whole is never seen lifted, so without this line the log would never say the
    /// fingers went.
    @Test func aTrackpadLeftWithNothingOnItIsLogged() throws {
        let (log, lines) = collecting()
        log.report([Contacts.down(1, on: 2)], at: 0)

        log.report([Contact](), at: 0.3)

        let line = try #require(lines.last)
        #expect(line.contains("trackpad 2"))
        #expect(line.contains("t=0.300"))
        #expect(line.contains("nothing on it"))
    }

    // MARK: - What a stop invalidates

    @Test func stoppingClearsWhatWasRemembered() {
        let (log, lines) = collecting()
        log.report([Contacts.down(1)], at: 0)

        log.report(.stopped, at: 0.05)
        log.report([Contacts.down(1)], at: 0)

        #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func theOtherTrackpadEventsLeaveWhatWasRememberedStanding() {
        let (log, lines) = collecting()
        log.report([Contacts.down(1)], at: 0)

        log.report(.gap, at: 0.02)
        log.report(.disconnected, at: 0.04)
        log.reportDeparturesUnwatched()
        log.report([Contacts.down(1)], at: 0)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    @Test func everyTrackpadEventThatDropsTouchesOrLosesATrackpadIsWordedAndNoOtherIs() {
        let events: [TrackpadEvent] = [.disconnected, .gap, .stopped]
        for event in events {
            let (log, lines) = collecting()

            log.report(event, at: 0)

            #expect(lines.count == 1)
            #expect(lines[0].contains(" "), "\(event) logged as \"\(lines[0])\", which is not a sentence")
        }
        let (log, lines) = collecting()
        log.reportDeparturesUnwatched()
        log.report(.touches([]), at: 0)
        log.report(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 0)
        log.report(.released, at: 0.1)
        #expect(lines.count == 1)
    }

    @Test func aContactIsNamedByTheEnginesId() throws {
        let (log, lines) = collecting()

        log.report([Contacts.down(7), Contacts.lifted(9)], at: 0.05)

        let line = try #require(lines.last)
        #expect(line.contains("@7 down"))
        #expect(line.contains("@9 lifted"))
        #expect(line.contains("t=0.050"))
    }

    // MARK: - What a gesture event says

    @Test func aStrayIsLoggedWithHowFarItWent() {
        let (log, lines) = collecting()

        log.report(.strayed(Settled.strayed(travelling: 18.4), at: 0))

        #expect(lines.contains { $0.contains("strayed 18.4 mm") })
    }

    @Test func aGestureIsLoggedInTheNotationItIsCountedIn() {
        let (log, lines) = collecting()

        log.report(.fired(Gesture.tap(fingers: 3, count: 2), at: 0))

        #expect(lines.contains { $0.contains("gesture 3F×2") })
    }

    @Test func aSwipeIsLoggedWithItsFingersAndDirection() {
        let (log, lines) = collecting()

        log.report(.fired(Gesture.swipe(fingers: 3, .left), at: 1.5))

        #expect(lines.filter { $0.contains("gesture 3F←") }.count == 1)
        #expect(lines.contains { $0.contains("t=1.500  gesture 3F←") })
    }

    @Test func aTapCarriesWhatItWasJudgedOn() throws {
        let (log, lines) = collecting()

        log.report(.tapped(Settled.tap(fingers: 3), at: 0))

        let line = try #require(lines.filter { $0.contains("tap ") }.first)
        #expect(line.contains("3F"))
        #expect(line.contains("ms"))
        #expect(line.contains("mm"))
    }

    @Test func everyGestureEventIsLoggedAtTheInstantItWasReached() {
        let (log, lines) = collecting()

        log.report(.tapped(Settled.tap(fingers: 2), at: 12.5))
        log.report(.strayed(Settled.strayed(travelling: 9), at: 13.25))
        log.report(.fired(Gesture.tap(fingers: 2, count: 1), at: 14))

        #expect(lines.filter { $0.contains("t=12.500") }.count == 1)
        #expect(lines.filter { $0.contains("t=13.250") }.count == 1)
        #expect(lines.filter { $0.contains("t=14.000") }.count == 1)
    }

    // MARK: - A gesture left to macOS

    @Test func aWithheldGestureNamesTheOptionThatHasIt() {
        let (log, lines) = collecting()

        log.report(withheld: Gesture.tap(fingers: 3, count: 2), by: .macOS(.lookUp), at: 14)

        #expect(lines.count == 1)
        #expect(lines[0].contains("3F×2"))
        #expect(lines[0].contains(SystemOption.lookUp.name))
        #expect(lines[0].contains("t=14.000"))
    }

    // MARK: - A launch that failed

    @Test func aFailedLaunchNamesWhatAndWhy() {
        let (log, lines) = collecting()

        log.report(failed: .shortcut(name: "Morning"), because: "exited with status 1")

        #expect(lines.count == 1)
        #expect(lines[0].contains("Morning"))
        #expect(lines[0].contains("exited with status 1"))
    }

    // MARK: - The registry

    @Test func anEmptyRegistryIsReportedRatherThanPassedOver() {
        let (log, lines) = collecting()

        log.report([Trackpad]())

        #expect(lines.count == 1)
        #expect(lines[0].contains("no trackpads"))
    }

    @Test func aTrackpadIsLoggedWithWhatTheRegistryKnowsAboutIt() {
        let (log, lines) = collecting()
        let trackpad = Trackpad(
            id: 42,
            productName: "Magic Trackpad",
            transport: Trackpad.Transport.bluetooth,
            serialNumber: "aa-bb-cc"
        )

        log.report([trackpad])

        #expect(lines.count == 1)
        for known in ["42", "Magic Trackpad", "Bluetooth", "aa-bb-cc"] {
            #expect(lines[0].contains(known), "\(known) is missing from \"\(lines[0])\"")
        }
    }

    /// A line that left out a missing serial would read as a shorter trackpad, not a quieter one.
    @Test func aFieldTheRegistryOmitsIsNamedRatherThanDropped() {
        let (log, lines) = collecting()
        let bare = Trackpad(id: 7)

        log.report([bare])

        for absence in ["(no product name)", "(no transport)", "(no serial)"] {
            #expect(lines[0].contains(absence), "\(absence) is missing from \"\(lines[0])\"")
        }
    }

    @Test func everyAttachedTrackpadGetsItsOwnLine() {
        let (log, lines) = collecting()
        let one = Trackpad(id: 1)
        let two = Trackpad(id: 2)

        log.report([one, two])

        #expect(lines.count == 2)
    }

    // MARK: - Switched off

    @Test func nothingIsWrittenWhileLoggingIsSwitchedOff() throws {
        let (log, lines) = collecting()
        log.isOn = false

        log.report([Contacts.down(1)], at: 0)
        log.report(.fired(Gesture.tap(fingers: 1, count: 1), at: 0.1))
        log.report(.gap, at: 0.2)
        log.reportDeparturesUnwatched()
        log.report([Trackpad]())
        log.report(withheld: Gesture.tap(fingers: 3, count: 1), by: .macOS(.lookUp), at: 0)
        log.report(failed: .shortcut(name: "Morning"), because: "exited with status 1")

        #expect(lines.isEmpty)
    }

    /// What a trackpad is is written once; a log turned on mid-session must introduce it again.
    @Test func switchingLoggingBackOnIntroducesTheTrackpadAgain() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1)], at: 0)
        log.isOn = false
        log.report([Contacts.down(1), Contacts.down(2)], at: 0)
        log.isOn = true
        log.report([Contacts.down(1), Contacts.down(2), Contacts.down(3)], at: 0)

                #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func settingTheSwitchToWhatItAlreadyIsForgetsNothing() {
        let (log, lines) = collecting()

        log.report([Contacts.down(1)], at: 0)
        log.isOn = true
        log.report([Contacts.down(1), Contacts.down(2)], at: 0)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    // MARK: - Written by hand

    private func collecting() -> (DebugLog, Lines) {
        let lines = Lines()
        return (DebugLog { lines.append($0) }, lines)
    }
}

/// Somewhere for a line to land: a class, so the closure and the test see the same lines.
@MainActor
private final class Lines {
    private var written: [String] = []

    var count: Int { written.count }
    var isEmpty: Bool { written.isEmpty }
    var last: String? { written.last }
    subscript(index: Int) -> String { written[index] }

    func append(_ line: String) { written.append(line) }
    func contains(_ matches: (String) -> Bool) -> Bool { written.contains(where: matches) }
    func filter(_ matches: (String) -> Bool) -> [String] { written.filter(matches) }
}
