import Foundation
import Recognition
import Testing
@testable import Trackpads
@testable import Logging
@testable import Recognition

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

    // MARK: - What a departure invalidates

    /// Keyed on trackpad numbers that are never reissued: a stale shape would meet new hardware.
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
        log.report(Notice.departuresUnwatched)
        log.report([down(1)], at: 0.1)

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    @Test func everyNoticeIsWordedRatherThanNamed() {
        for notice in [Notice.tapReenabled, .trackpadsForgotten, .departuresUnwatched] {
            let (log, lines) = collecting()

            log.report(notice)

            #expect(lines.count == 1)
            #expect(lines[0].contains(" "), "\(notice) logged as \"\(lines[0])\", which is not a sentence")
        }
    }

    // MARK: - What an outcome says

    @Test func aSwipeIsLoggedWithHowFarItWent() {
        let (log, lines) = collecting()

        log.report(.refused(refusal(travelling: 18.4), at: 0))

        #expect(lines.contains { $0.contains("travelled 18.4 mm") })
    }

    @Test func aGestureIsLoggedInTheNotationItIsCountedIn() {
        let (log, lines) = collecting()

        log.report(.fired(Gesture.taps(fingers: 3, count: 2), at: 0))

        #expect(lines.contains { $0.contains("gesture 3F×2") })
    }

    @Test func aTapCarriesWhatItWasJudgedOn() throws {
        let (log, lines) = collecting()

        log.report(.tap(tap(fingers: 3), at: 0))

        let line = try #require(lines.filter { $0.contains("tap ") }.first)
        #expect(line.contains("3F"))
        #expect(line.contains("ms"))
        #expect(line.contains("mm"))
    }

    @Test func everyOutcomeIsLoggedAtTheInstantItSettled() {
        let (log, lines) = collecting()

        log.report(.tap(tap(fingers: 2), at: 12.5))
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

    // MARK: - The registry, worded elsewhere

    /// Lines, not trackpads: this module cannot see a `Trackpad`.
    @Test func registryLinesAreWrittenAsTheyCome() {
        let (log, lines) = collecting()

        log.report(registry: ["trackpad 1  Magic Trackpad", "trackpad 2  Built-in"])

        #expect(lines.count == 2)
        #expect(lines[0].contains("Magic Trackpad"))
    }

    // MARK: - Switched off

    /// Every kind of line, since one left ungated would keep a switched-off log writing.
    @Test func nothingIsWrittenWhileLoggingIsSwitchedOff() throws {
        let (log, lines) = collecting()
        log.isOn = false

        log.report([down(1)], at: 0)
        log.report(.fired(Gesture.taps(fingers: 1, count: 1), at: 0.1))
        log.report(Notice.tapReenabled)
        log.report(registry: ["trackpad 1"])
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

    /// Built through the engine: nothing outside `Recognition` can make a `Stroke`.
    private func tap(fingers: Int) -> Stroke {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read((1 ... fingers).map { down($0) }, at: 0)
        // A clear pad settles its group at the lift; one with a finger down waits the interval out.
        let settled = recogniser.read((1 ... fingers).map { up($0) }, at: 0.070)
            + recogniser.read([], at: 0.2)
        for outcome in settled {
            if case let .tap(tap, _) = outcome { return tap }
        }
        preconditionFailure("the engine settled no tap from a clean one")
    }

    private func refusal(travelling distance: Double) -> Stroke {
        var recogniser = Recogniser(thresholds: Thresholds())
        let slid = Sample(
            touch: Touch(value: 1), trackpad: TrackpadNumber(value: 1),
            position: Position(x: 10 + distance, y: 10), phase: .down, size: size
        )
        _ = recogniser.read([down(1), down(2), down(3)], at: 0)
        _ = recogniser.read([slid, down(2), down(3)], at: 0.030)
        let settled = recogniser.read([up(1), up(2), up(3)], at: 0.070)
            + recogniser.read([], at: 0.2)
        for outcome in settled {
            if case let .refused(stroke, _) = outcome { return stroke }
        }
        preconditionFailure("the engine refused nothing from a slide")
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
