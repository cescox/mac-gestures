import Foundation
import Recognition
import Testing
import Trackpads

/// What the log decides to say, read off a collector rather than out of `os_log`.
@Suite @MainActor struct DebugLogTests {
    // MARK: - What is on a trackpad is logged when it changes, and not otherwise

    /// Mandatory, not tidiness: this runs inside the event tap's callback, and macOS disables a tap
    /// whose callback is slow.
    @Test func samplesWithTheSameTouchesAsTheLastAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([Samples.down(1)], at: 0)
        let after = lines.count
        log.report([Samples.down(1)], at: 1)

        #expect(lines.count == after)
    }

    /// The stream lists the same touches in varying order; that is not a change.
    @Test func theSameTouchesInAnotherOrderAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([Samples.down(1), Samples.down(2)], at: 0)
        let after = lines.count
        log.report([Samples.down(2), Samples.down(1)], at: 1)

        #expect(lines.count == after)
    }

    @Test func aTouchLandingIsAChangeAndIsLogged() {
        let (log, lines) = collecting()

        log.report([Samples.down(1)], at: 0)
        let after = lines.count
        log.report([Samples.down(1), Samples.down(2)], at: 1)

        #expect(lines.count > after)
    }

    /// The numbers match on both sides of a lift, so the compared shape must carry the phase.
    @Test func aTouchLiftingIsAChangeEvenThoughTheNumbersMatch() {
        let (log, lines) = collecting()

        log.report([Samples.down(1)], at: 0)
        let after = lines.count
        log.report([Samples.lifted(1)], at: 1)

        #expect(lines.count > after)
    }

    @Test func eachTrackpadIsComparedOnlyAgainstItself() {
        let (log, lines) = collecting()

        log.report([Samples.down(1, on: 1)], at: 0)
        log.report([Samples.down(2, on: 2)], at: 1)
        let after = lines.count
        log.report([Samples.down(1, on: 1)], at: 2)

        #expect(lines.count == after)
    }

    @Test func theFirstSamplesFromATrackpadAnnounceIt() {
        let (log, lines) = collecting()

        log.report([Samples.down(1, on: 3)], at: 0)

        #expect(lines.contains { $0.contains("trackpad 3 first seen") })
    }

    @Test func aSecondReportFromTheSameTrackpadDoesNotAnnounceItAgain() {
        let (log, lines) = collecting()

        log.report([Samples.down(1, on: 3)], at: 0)
        log.report([Samples.down(1, on: 3), Samples.down(2, on: 3)], at: 1)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    // MARK: - What a stop invalidates

    /// What it remembers is keyed on trackpad numbers the sensor never reissues, so a shape left
    /// standing would be compared against different hardware.
    @Test func trackpadsForgottenClearsWhatWasRemembered() {
        let (log, lines) = collecting()
        log.report([Samples.down(1)], at: 0)

        log.report(Notice.trackpadsForgotten)
        log.report([Samples.down(1)], at: 0.1)

        #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func theOtherNoticesLeaveWhatWasRememberedStanding() {
        let (log, lines) = collecting()
        log.report([Samples.down(1)], at: 0)

        log.report(Notice.tapReenabled)
        log.report(Notice.trackpadLeft)
        log.report(Notice.departuresUnwatched)
        log.report([Samples.down(1)], at: 0.1)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    @Test func everyNoticeIsWordedRatherThanNamed() {
        for notice in [Notice.tapReenabled, .trackpadLeft, .trackpadsForgotten, .departuresUnwatched] {
            let (log, lines) = collecting()

            log.report(notice)

            #expect(lines.count == 1)
            #expect(lines[0].contains(" "), "\(notice) logged as \"\(lines[0])\", which is not a sentence")
        }
    }

    // MARK: - What an outcome says

    @Test func aRefusalIsLoggedWithHowFarItWent() {
        let (log, lines) = collecting()

        log.report(.refused(Settled.refusal(travelling: 18.4), at: 0))

        #expect(lines.contains { $0.contains("travelled 18.4 mm") })
    }

    @Test func aGestureIsLoggedInTheNotationItIsCountedIn() {
        let (log, lines) = collecting()

        log.report(.fired(Gesture.taps(fingers: 3, count: 2), at: 0))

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

        log.report(.accepted(Settled.tap(fingers: 3), at: 0))

        let line = try #require(lines.filter { $0.contains("tap ") }.first)
        #expect(line.contains("3F"))
        #expect(line.contains("ms"))
        #expect(line.contains("mm"))
    }

    @Test func everyOutcomeIsLoggedAtTheInstantItSettled() {
        let (log, lines) = collecting()

        log.report(.accepted(Settled.tap(fingers: 2), at: 12.5))
        log.report(.refused(Settled.refusal(travelling: 9), at: 13.25))
        log.report(.fired(Gesture.taps(fingers: 2, count: 1), at: 14))

        #expect(lines.filter { $0.contains("t=12.500") }.count == 1)
        #expect(lines.filter { $0.contains("t=13.250") }.count == 1)
        #expect(lines.filter { $0.contains("t=14.000") }.count == 1)
    }

    // MARK: - A gesture left to macOS

    @Test func aWithheldGestureNamesTheOptionThatHasIt() {
        let (log, lines) = collecting()

        log.report(withheld: Gesture.taps(fingers: 3, count: 2), by: .lookUp, at: 14)

        #expect(lines.count == 1)
        #expect(lines[0].contains("3F×2"))
        #expect(lines[0].contains(SystemOption.lookUp.name))
        #expect(lines[0].contains("t=14.000"))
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

    /// Every kind of line, since one left ungated would keep a switched-off log writing.
    @Test func nothingIsWrittenWhileLoggingIsSwitchedOff() throws {
        let (log, lines) = collecting()
        log.isOn = false

        log.report([Samples.down(1)], at: 0)
        log.report(.fired(Gesture.taps(fingers: 1, count: 1), at: 0.1))
        log.report(Notice.tapReenabled)
        log.report([Trackpad]())
        log.report(withheld: Gesture.taps(fingers: 3, count: 1), by: .lookUp, at: 0)

        #expect(lines.isEmpty)
    }

    /// What a trackpad is is written once; a log turned on mid-session must introduce it again.
    @Test func switchingLoggingBackOnIntroducesTheTrackpadAgain() {
        let (log, lines) = collecting()

        log.report([Samples.down(1)], at: 0)
        log.isOn = false
        log.report([Samples.down(1), Samples.down(2)], at: 0.1)
        log.isOn = true
        log.report([Samples.down(1), Samples.down(2), Samples.down(3)], at: 0.2)

                #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func settingTheSwitchToWhatItAlreadyIsForgetsNothing() {
        let (log, lines) = collecting()

        log.report([Samples.down(1)], at: 0)
        log.isOn = true
        log.report([Samples.down(1), Samples.down(2)], at: 0.1)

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
    subscript(index: Int) -> String { written[index] }

    func append(_ line: String) { written.append(line) }
    func contains(_ matches: (String) -> Bool) -> Bool { written.contains(where: matches) }
    func filter(_ matches: (String) -> Bool) -> [String] { written.filter(matches) }
}
