import Foundation
import Frames
import Testing
@testable import TrackpadSensor
@testable import Logging
@testable import Recogniser

/// What the log decides to say, read off a collector rather than out of `os_log`.
@Suite @MainActor struct TrackpadLogTests {
    // MARK: - A frame is logged when it changes, and not otherwise

    /// Mandatory, not tidiness: this runs inside the event tap's callback, and macOS disables a tap
    /// whose callback is slow.
    @Test func aFrameWithTheSameContactsAsTheLastIsNotLoggedAgain() {
        let (log, lines) = collecting()

        log.report(frame(contacts: [down(1)]))
        let afterFirst = lines.count
        log.report(frame(contacts: [down(1)], at: 0.1))
        log.report(frame(contacts: [down(1)], at: 0.2))

        #expect(lines.count == afterFirst)
    }

    @Test func aContactLandingIsAChangeAndIsLogged() {
        let (log, lines) = collecting()

        log.report(frame(contacts: [down(1)]))
        let afterFirst = lines.count
        log.report(frame(contacts: [down(1), down(2)], at: 0.1))

        #expect(lines.count == afterFirst + 1)
    }

    @Test func aContactLiftingIsAChangeEvenThoughTheNumbersMatch() {
        let (log, lines) = collecting()

        log.report(frame(contacts: [down(1)]))
        let afterFirst = lines.count
        log.report(frame(contacts: [lifted(1)], at: 0.1))

        #expect(lines.count == afterFirst + 1)
    }

    @Test func eachTrackpadIsComparedOnlyAgainstItself() {
        let (log, lines) = collecting()

        log.report(frame(trackpad: 1, contacts: [down(1)]))
        log.report(frame(trackpad: 2, contacts: [down(1)], at: 0.1))
        let afterBoth = lines.count
        log.report(frame(trackpad: 1, contacts: [down(1)], at: 0.2))

        #expect(lines.count == afterBoth)
    }

    @Test func theFirstFrameFromATrackpadAnnouncesIt() {
        let (log, lines) = collecting()

        log.report(frame(contacts: [down(1)]))

        #expect(lines.contains { $0.contains("first seen") })
    }

    @Test func aSecondFrameFromTheSameTrackpadDoesNotAnnounceItAgain() {
        let (log, lines) = collecting()

        log.report(frame(contacts: [down(1)]))
        log.report(frame(contacts: [down(1), down(2)], at: 0.1))

        #expect(lines.filter { $0.contains("first seen") }.count == 1)
    }

    // MARK: - What a departure invalidates

    /// Keyed on trackpad numbers that are never reissued: a stale shape would meet new hardware.
    @Test func trackpadsForgottenClearsWhatWasRemembered() {
        let (log, lines) = collecting()
        log.report(frame(contacts: [down(1)]))

        log.report(Notice.trackpadsForgotten)
        log.report(frame(contacts: [down(1)], at: 0.1))

        #expect(lines.filter { $0.contains("first seen") }.count == 2)
    }

    @Test func theOtherNoticesLeaveWhatWasRememberedStanding() {
        let (log, lines) = collecting()
        log.report(frame(contacts: [down(1)]))

        log.report(Notice.tapReenabled)
        log.report(Notice.departuresUnwatched)
        log.report(frame(contacts: [down(1)], at: 0.1))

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

    // MARK: - What a recognition says

    /// The engine's own word for a refusal, never a sentence: refusals are tallied under these
    /// names, and a reworded log could not be read against them.
    @Test func aRefusalIsLoggedUnderTheNameItIsTalliedBy() {
        let (log, lines) = collecting()

        log.report(recognition(at: 1, .tapRefused(cohort(fingers: 3), .staggeredLift)))

        #expect(lines[0].contains("staggeredLift"), "logged as \"\(lines[0])\"")
    }

    @Test func aGestureIsLoggedInTheNotationItIsCountedIn() {
        let (log, lines) = collecting()

        log.report(recognition(at: 1, .gesture(Gesture(fingers: 3, taps: 2))))

        #expect(lines[0].contains("3F×2"), "logged as \"\(lines[0])\"")
    }

    @Test func anAcceptedTapCarriesWhatItWasJudgedOn() {
        let (log, lines) = collecting()

        log.report(recognition(at: 1, .tapAccepted(cohort(fingers: 4), members: members(4))))

        #expect(lines[0].contains("4F"), "logged as \"\(lines[0])\"")
        #expect(lines[0].contains("ms"), "logged as \"\(lines[0])\"")
        #expect(lines[0].contains("mm"), "logged as \"\(lines[0])\"")
    }

    @Test func everyRecognitionIsLoggedAtTheInstantItSettled() {
        let outcomes: [Recognition.Outcome] = [
            .tapAccepted(cohort(fingers: 3), members: members(3)),
            .tapRefused(cohort(fingers: 3), .travelled),
            .gesture(Gesture(fingers: 3, taps: 1)),
        ]
        for outcome in outcomes {
            let (log, lines) = collecting()

            log.report(recognition(at: 12.345, outcome))

            #expect(lines[0].contains("12.345"), "logged as \"\(lines[0])\"")
        }
    }

    // MARK: - The registry, read once at launch

    /// Empty with a trackpad attached means the sandbox hides the registry.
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

    // MARK: - Frames written by hand

    /// A reference box, so reading it after the fact sees everything the log wrote.
    private func collecting() -> (TrackpadLog, Lines) {
        let lines = Lines()
        return (TrackpadLog { lines.append($0) }, lines)
    }

    private func frame(
        trackpad: Int = 1, contacts: [Contact], at time: TimeInterval = 0
    ) -> Frame {
        Frame(
            trackpad: TrackpadNumber(value: trackpad),
            size: Size(pointsWide: 442, pointsHigh: 312),
            time: time,
            contacts: contacts
        )
    }

    private func down(_ number: Int) -> Contact {
        Contact(number: ContactNumber(value: number), position: Point(x: 0.5, y: 0.5), phase: .down)
    }

    private func lifted(_ number: Int) -> Contact {
        Contact(number: ContactNumber(value: number), position: Point(x: 0.5, y: 0.5), phase: .lifted)
    }

    private func recognition(at time: TimeInterval, _ outcome: Recognition.Outcome) -> Recognition {
        Recognition(time: time, outcome: outcome)
    }

    private func cohort(fingers: Int) -> CohortMetrics {
        CohortMetrics(fingers: fingers, duration: 0.05, liftSpread: 0.01, maxTravel: 1.2, span: 40)
    }

    private func members(_ fingers: Int) -> [ContactNumber] {
        (1...fingers).map { ContactNumber(value: $0) }
    }
}

/// Somewhere for a line to land; a class, so the log's closure and the test share one array.
@MainActor
private final class Lines {
    private var written: [String] = []

    var count: Int { written.count }
    subscript(index: Int) -> String { written[index] }

    func append(_ line: String) { written.append(line) }
    func contains(_ matches: (String) -> Bool) -> Bool { written.contains(where: matches) }
    func filter(_ matches: (String) -> Bool) -> [String] { written.filter(matches) }
}
