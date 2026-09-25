import Foundation
import Recognition
import Testing
import Trackpads

/// What the log decides to say, read off a collector rather than out of `os_log`.
@Suite @MainActor struct TrackpadLogTests {
    // MARK: - What is on a trackpad is logged when it changes, and not otherwise

    /// Mandatory, not tidiness: this runs inside the event tap's callback, and macOS disables a tap
    /// whose callback is slow.
    @Test func samplesWithTheSameTouchesAsTheLastAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([down(1)], at: 0)
        let after = lines.count
        log.report([down(1)], at: 1)

        #expect(lines.count == after)
    }

    /// The stream lists the same touches in varying order; that is not a change.
    @Test func theSameTouchesInAnotherOrderAreNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report([down(1), down(2)], at: 0)
        let after = lines.count
        log.report([down(2), down(1)], at: 1)

        #expect(lines.count == after)
    }

    @Test func aTouchLandingIsAChangeAndIsLogged() {
        let (log, lines) = collecting()

        log.report([down(1)], at: 0)
        let after = lines.count
        log.report([down(1), down(2)], at: 1)

        #expect(lines.count > after)
    }

    /// The numbers match on both sides of a lift, so the compared shape must carry the phase.
    @Test func aTouchLiftingIsAChangeEvenThoughTheNumbersMatch() {
        let (log, lines) = collecting()

        log.report([down(1)], at: 0)
        let after = lines.count
        log.report([up(1)], at: 1)

        #expect(lines.count > after)
    }

    @Test func eachTrackpadIsComparedOnlyAgainstItself() {
        let (log, lines) = collecting()

        log.report([down(1, on: 1)], at: 0)
        log.report([down(2, on: 2)], at: 1)
        let after = lines.count
        log.report([down(1, on: 1)], at: 2)

        #expect(lines.count == after)
    }

    @Test func theFirstSamplesFromATrackpadAnnounceIt() {
        let (log, lines) = collecting()

        log.report([down(1, on: 3)], at: 0)

        #expect(lines.contains { $0.contains("trackpad 3 first seen") })
    }

    @Test func aSecondReportFromTheSameTrackpadDoesNotAnnounceItAgain() {
        let (log, lines) = collecting()

        log.report([down(1, on: 3)], at: 0)
        log.report([down(1, on: 3), down(2, on: 3)], at: 1)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    // MARK: - What a stop invalidates

    /// What it remembers is keyed on trackpad numbers the sensor never reissues, so a shape left
    /// standing would be compared against different hardware.
    @Test func trackpadsForgottenClearsWhatWasRemembered() {
        let (log, lines) = collecting()
        log.report([down(1)], at: 0)

        log.report(Notice.trackpadsForgotten)
        log.report([down(1)], at: 0.1)

        #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func theOtherNoticesLeaveWhatWasRememberedStanding() {
        let (log, lines) = collecting()
        log.report([down(1)], at: 0)

        log.report(Notice.tapReenabled)
        log.report(Notice.trackpadLeft)
        log.report(Notice.departuresUnwatched)
        log.report([down(1)], at: 0.1)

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

        log.report(.refused(refusal(travelling: 18.4), at: 0))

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

        log.report(.accepted(tap(fingers: 3), at: 0))

        let line = try #require(lines.filter { $0.contains("tap ") }.first)
        #expect(line.contains("3F"))
        #expect(line.contains("ms"))
        #expect(line.contains("mm"))
    }

    @Test func everyOutcomeIsLoggedAtTheInstantItSettled() {
        let (log, lines) = collecting()

        log.report(.accepted(tap(fingers: 2), at: 12.5))
        log.report(.refused(refusal(travelling: 9), at: 13.25))
        log.report(.fired(Gesture.taps(fingers: 2, count: 1), at: 14))

        #expect(lines.filter { $0.contains("t=12.500") }.count == 1)
        #expect(lines.filter { $0.contains("t=13.250") }.count == 1)
        #expect(lines.filter { $0.contains("t=14.000") }.count == 1)
    }

    // MARK: - A gesture left to macOS

    @Test func aWithheldGestureNamesTheOptionThatHasIt() {
        let (log, lines) = collecting()

        log.report(withheld: Gesture.taps(fingers: 3, count: 2), by: "Look up & data detectors", at: 14)

        #expect(lines.count == 1)
        #expect(lines[0].contains("3F×2"))
        #expect(lines[0].contains("Look up & data detectors"))
        #expect(lines[0].contains("t=14.000"))
    }

    // MARK: - The registry

    @Test func anEmptyRegistryIsReportedRatherThanPassedOver() {
        let (log, lines) = collecting()

        log.report([Trackpad]())

        #expect(lines.count == 1)
        #expect(lines[0].contains("no trackpads"))
    }

    @Test func aTrackpadIsLoggedWithWhatTheRegistryKnowsAboutIt() throws {
        let (log, lines) = collecting()
        let trackpad = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 42),
            "Product": "Magic Trackpad",
            "Transport": "Bluetooth",
            "SerialNumber": "aa-bb-cc",
        ]))

        log.report([trackpad])

        #expect(lines.count == 1)
        for known in ["42", "Magic Trackpad", "Bluetooth", "aa-bb-cc"] {
            #expect(lines[0].contains(known), "\(known) is missing from \"\(lines[0])\"")
        }
    }

    /// A line that left out a missing serial would read as a shorter trackpad, not a quieter one.
    @Test func aFieldTheRegistryOmitsIsNamedRatherThanDropped() throws {
        let (log, lines) = collecting()
        let bare = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 7)]))

        log.report([bare])

        for absence in ["(no product name)", "(no transport)", "(no serial)"] {
            #expect(lines[0].contains(absence), "\(absence) is missing from \"\(lines[0])\"")
        }
    }

    @Test func everyAttachedTrackpadGetsItsOwnLine() throws {
        let (log, lines) = collecting()
        let one = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 1)]))
        let two = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 2)]))

        log.report([one, two])

        #expect(lines.count == 2)
    }

    // MARK: - Switched off

    /// Every kind of line, since one left ungated would keep a switched-off log writing.
    @Test func nothingIsWrittenWhileLoggingIsSwitchedOff() throws {
        let (log, lines) = collecting()
        log.isOn = false

        log.report([down(1)], at: 0)
        log.report(.fired(Gesture.taps(fingers: 1, count: 1), at: 0.1))
        log.report(Notice.tapReenabled)
        log.report([Trackpad]())
        log.report(withheld: Gesture.taps(fingers: 3, count: 1), by: "Look up & data detectors", at: 0)

        #expect(lines.isEmpty)
    }

    /// What a trackpad is is written once; a log turned on mid-session must introduce it again.
    @Test func switchingLoggingBackOnIntroducesTheTrackpadAgain() {
        let (log, lines) = collecting()

        log.report([down(1)], at: 0)
        log.isOn = false
        log.report([down(1), down(2)], at: 0.1)
        log.isOn = true
        log.report([down(1), down(2), down(3)], at: 0.2)

                #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func settingTheSwitchToWhatItAlreadyIsForgetsNothing() {
        let (log, lines) = collecting()

        log.report([down(1)], at: 0)
        log.isOn = true
        log.report([down(1), down(2)], at: 0.1)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    // MARK: - Written by hand

    private func collecting() -> (TrackpadLog, Lines) {
        let lines = Lines()
        return (TrackpadLog { lines.append($0) }, lines)
    }

    private let size = Size(millimetresWide: 156, high: 110)

    private func down(_ touch: Int, on trackpad: Int = 1) -> Sample {
        Sample(
            touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
            position: Position(x: 10, y: 10), phase: .down, size: size
        )
    }

    private func up(_ touch: Int, on trackpad: Int = 1) -> Sample {
        Sample(
            touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
            position: Position(x: 10, y: 10), phase: .lifted, size: size
        )
    }

    /// Written as a literal: the log reads only the count, the first landing and the travel.
    private func tap(fingers: Int) -> Stroke {
        Stroke(contacts: (1 ... fingers).map { contact($0, slid: 0) }, tapWindowCloses: landed + Thresholds().tapWindow)
    }

    /// Three fingers that strayed, so the hand went nowhere together and nothing reads as a swipe.
    private func refusal(travelling distance: Double) -> Stroke {
        Stroke(
            contacts: zip(1 ... 3, [distance, -distance, 0]).map { contact($0, slid: $1) },
            tapWindowCloses: landed + Thresholds().tapWindow
        )
    }

    private let landed: Instant = 0
    private let lifted: Instant = 0.070

    private func contact(_ finger: Int, slid distance: Double) -> Contact {
        Contact(
            touch: Touch(value: finger), trackpad: TrackpadNumber(value: 1), size: size,
            origin: Position(x: 10, y: 10), position: Position(x: 10 + distance, y: 10),
            landed: landed, lifted: lifted, travel: Millimetres(abs(distance))
        )
    }
}

/// Somewhere for a line to land; a class, so the log's closure and the test share one array.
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
