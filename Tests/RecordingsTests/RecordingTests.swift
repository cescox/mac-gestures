import Foundation
import Recognition
import Testing

@testable import Recordings

/// What a recording writes and what it throws away, asserted on disk line by line. Retention is
/// checked with files dated in the past, never waited for.
@Suite struct RecordingTests {
    // MARK: - What the file says

    @Test func everyReadingIsWrittenAsItArrived() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([
            reading(1, on: 7, at: Point(x: 0.25, y: 0.75), phase: .began),
            reading(2, on: 7, at: Point(x: 0.5, y: 0.5), phase: .stationary),
        ], at: 10.5)
        writer.take([reading(1, on: 7, at: Point(x: 0.26, y: 0.75), phase: .cancelled)], at: 10.6)
        writer.flush()

        let reports = scratch.reports
        #expect(reports.map(\.at) == [0, 0.1])
        #expect(reports[0].touches.map(\.phase) == ["began", "stationary"])
        #expect(reports[0].touches.map(\.x) == [0.25, 0.5])
        #expect(reports[0].touches.map(\.y) == [0.75, 0.5])
        // Stated once on a trackpad line, in millimetres rather than the points `NSTouch` reports.
        let millimetres = Size(pointsWide: 442, pointsHigh: 312)
        #expect(scratch.trackpads.count == 1)
        #expect(scratch.trackpads.map(\.width) == [Line.millimetres(millimetres.width)])
        #expect(scratch.trackpads.map(\.height) == [Line.millimetres(millimetres.height)])
        #expect(reports[1].touches.map(\.phase) == ["cancelled"])
    }

    @Test func whatIsWrittenReplaysIntoTheSamplesTheSensorWouldHaveReported() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        var live = Sampling()
        var expected: [Sample] = []
        for (time, readings) in Self.aTap() {
            expected += live.samples(from: readings, at: time)
            writer.take(readings, at: time)
        }
        writer.flush()

        var replayed = Sampling()
        let samples = try scratch.events().flatMap { event -> [Sample] in
            guard case let .report(readings, at) = event else { return [] }
            return replayed.samples(from: readings, at: at)
        }

        #expect(samples.count == expected.count)
        #expect(samples.map(\.touch) == expected.map(\.touch))
        #expect(samples.map(\.trackpad) == expected.map(\.trackpad))
        #expect(samples.map(\.phase) == expected.map(\.phase))
        // The tolerance is the file's own precision: size to a hundredth of a millimetre, positions
        // to five decimal places.
        let sizeDrift = zip(samples, expected).map {
            max(abs($0.size.width - $1.size.width), abs($0.size.height - $1.size.height))
        }.max() ?? 0
        let positionDrift = zip(samples, expected).map {
            max(abs($0.position.x - $1.position.x), abs($0.position.y - $1.position.y))
        }.max() ?? 0
        #expect(sizeDrift < 0.01, "the size came back \(sizeDrift) mm out")
        #expect(positionDrift < 0.01, "positions came back \(positionDrift) mm out")
    }

    @Test func aPressIsWrittenBetweenTheReportsItArrivedAmongAndReadsBack() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1), reading(2, on: 1), reading(3, on: 1)], at: 10)
        writer.take(Press(at: 10.2, button: 0, clicks: 1, flags: 0))
        writer.take([reading(1, on: 1, phase: .ended)], at: 10.3)
        writer.flush()

        let events = try scratch.events()
        #expect(events.count == 3)
        guard case let .press(press) = events[1] else { Issue.record("not a press"); return }
        #expect(press == Press(at: 0.2, button: 0, clicks: 1, flags: 0))
    }

    @Test func aPressIsNotWhatAMarkPointsAt() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.take(Press(at: 1.5, button: 0, clicks: 1, flags: 0))
        writer.mark()
        writer.flush()

        #expect(scratch.marks.map(\.at) == [0])
    }

    @Test func aTrackpadStatesItsSizeOnceAndBeforeItIsUsed() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.take([reading(1, on: 1), reading(2, on: 1)], at: 2)
        writer.flush()

        #expect(scratch.trackpads.count == 1)
        let kinds = scratch.lines().read.map { line -> String in
            switch line {
            case .trackpad: "trackpad"
            case .report: "report"
            case .mark: "mark"
            case .press: "press"
            }
        }
        #expect(kinds == ["trackpad", "report", "report"])
    }

    @Test func eachFileRestatesEveryTrackpadItKnows() throws {
        let (scratch, writer) = recording(retention: Retention(fileBytes: 300))
        defer { scratch.remove() }

        for time in stride(from: 1.0, through: 40.0, by: 1.0) {
            writer.take([reading(1, on: 1), reading(2, on: 1)], at: Instant(time))
            writer.flush()
        }

        let files = scratch.files()
        #expect(files.count > 1)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(text.contains("\"width\""), "\(file.lastPathComponent) states no trackpad size")
        }
    }

    /// The subtraction is made in one place; made in two, a later file would state its times as an
    /// offset into a file no longer open.
    @Test func eachFileRunsFromItsOwnFirstLine() throws {
        let (scratch, writer) = recording(retention: Retention(fileBytes: 300))
        defer { scratch.remove() }

        // Far from zero, so a file never rebased fails as loudly as one rebased against the wrong
        // origin.
        for time in stride(from: 1000.0, through: 1040.0, by: 1.0) {
            writer.take([reading(1, on: 1), reading(2, on: 1)], at: Instant(time))
            writer.flush()
        }

        let files = scratch.files()
        #expect(files.count > 1)
        for file in files {
            let reports = scratch.lines(of: file).read.compactMap {
                if case let .report(report) = $0 { report } else { nil }
            }
            #expect(reports.first?.at == 0, "\(file.lastPathComponent) does not run from its own zero")
        }
    }

    /// The stream reports a `Float` widened to a `Double`; digits past five places are the
    /// widening.
    @Test func positionsAreWrittenToFiveDecimalPlaces() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1, at: Point(x: 0.3207550048828125, y: 0.5))], at: 1)
        writer.flush()

        let touch = try #require(scratch.reports.first?.touches.first)
        #expect(touch.x == 0.32076)
        #expect(touch.y == 0.5)
    }

    @Test func touchesAndTrackpadsAreNumberedSeparately() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 9), reading(2, on: 9)], at: 1)
        writer.flush()

        let report = try #require(scratch.reports.first)
        #expect(report.touches.map(\.identity) == [1, 2])
        #expect(report.trackpad == 1)
    }

    @Test func twoTrackpadsInOneEventAreTwoReportsInTrackpadOrder() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 0), reading(2, on: 4), reading(3, on: 0)], at: 1)
        writer.flush()

        let reports = scratch.reports
        #expect(reports.map(\.at) == [0, 0])
        #expect(reports.map(\.trackpad) == [1, 2])
        #expect(reports.map { $0.touches.map(\.identity) } == [[1, 3], [2]])
        #expect(scratch.trackpads.map(\.trackpad).sorted() == [1, 2])
    }

    @Test func oneIdentityAcrossTwoEventsKeepsOneNumber() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.take([reading(1, on: 1), reading(2, on: 1)], at: 2)
        writer.flush()

        let reports = scratch.reports
        #expect(reports[0].touches[0].identity == reports[1].touches[0].identity)
        #expect(reports[1].touches[0].identity != reports[1].touches[1].identity)
    }

    /// No line states a date, so a cut renamed into a corpus carries none to strip.
    @Test func theOnlyWallClockARecordingHasIsItsName() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        let before = Date()
        writer.take([reading(1, on: 1)], at: 100)
        writer.take([reading(1, on: 1)], at: 102.5)
        writer.flush()

        let file = try #require(scratch.files().first)
        let named = try #require(Recording.opened(from: file))
        #expect(abs(named.timeIntervalSince(before)) < 1)
        #expect(scratch.reports.map(\.at) == [0, 2.5])
    }

    /// Machine uptime would otherwise be on every line of a recording and every cut taken from one.
    @Test func aFilesTimesSayNothingAboutTheMachine() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        // Six days of uptime, as on a machine left running.
        writer.take([reading(1, on: 1)], at: 519_284.318)
        writer.take([reading(1, on: 1)], at: 519_284.5)
        writer.flush()

        #expect(scratch.reports.map(\.at) == [0, 0.182])
        #expect(scratch.trackpads.map(\.at) == [0])
    }

    // MARK: - Finding the moment

    @Test func everyRecognitionIsWrittenAsALine() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.mark(.accepted(Self.aSettledTap(), at: 2))
        writer.mark(.refused(Self.aRefusal(travelling: 18.4), at: 3))
        writer.mark(.fired(Gesture.taps(fingers: 3, count: 2), at: 4))
        writer.mark(.fired(Gesture.click(fingers: 4), at: 5))
        writer.flush()

        let marks = scratch.marks
        #expect(marks.map(\.mark) == ["tap", "travelled", "gesture", "click"])
        #expect(marks.map(\.at) == [1, 2, 3, 4])
        #expect(marks[3].fingers == 4)
        #expect(marks[1].reason == "18.4 mm")
        #expect(marks[2].fingers == 3)
        #expect(marks[2].taps == 2)
    }

    /// A mark is a place to look, not a save: it lands on the last instant the stream mentioned.
    @Test func aManualMarkLandsAtTheLastInstantTheStreamMentionedAndSaysHowLongAfter() throws {
        var now: TimeInterval = 100
        let (scratch, writer) = recording(clock: { now }); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        now = 105
        writer.take([reading(1, on: 1)], at: 2.5)
        now = 105.43
        writer.mark()
        writer.flush()

        #expect(scratch.marks.map(\.mark) == ["marked"])
        #expect(scratch.marks.map(\.at) == [1.5])
        #expect(scratch.marks.map(\.after) == [0.43])
    }

    @Test func aMarkBeforeTheStreamHasSaidAnythingIsNotWritten() {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.mark()
        writer.flush()

        #expect(scratch.marks.isEmpty)
    }

    // MARK: - Switched off

    @Test func nothingIsWrittenWhileTheRecordingIsOff() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory)
        let writer = Recording.Writer(recording, flushingEvery: nil)

        writer.take([reading(1, on: 1)], at: 1)
        writer.mark(.accepted(Self.aSettledTap(), at: 2))
        writer.flush()

        #expect(recording.bytes() == 0)
        #expect(scratch.files().isEmpty)
    }

    // MARK: - Retention

    @Test func aFileIsClosedAndAnotherOpenedOnceItPassesItsSize() {
        let (scratch, writer) = recording(retention: Retention(fileBytes: 400))
        defer { scratch.remove() }

        for time in stride(from: 1.0, through: 40.0, by: 1.0) {
            writer.take([reading(1, on: 1), reading(2, on: 1)], at: Instant(time))
            writer.flush()
        }

        #expect(scratch.files().count > 1)
    }

    @Test func aFileOlderThanTheRetentionIsDeleted() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, retention: Retention(days: 7))
        scratch.write(aged: 8, bytes: 10)
        scratch.write(aged: 1, bytes: 10)

        recording.prune()

        #expect(scratch.files().count == 1)
    }

    @Test func theOldestGoesFirstWhenTheRecordingIsOverItsSizeCap() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, retention: Retention(bytes: 250))
        scratch.write(aged: 3, bytes: 100)
        scratch.write(aged: 2, bytes: 100)
        scratch.write(aged: 1, bytes: 100)

        recording.prune()

        #expect(scratch.files().count == 2)
        #expect(recording.bytes() <= 250)
    }

    /// Under a size cap that would keep all three, the oldest two are still too old.
    @Test func ageAndSizeAreBothApplied() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, retention: Retention(days: 2, bytes: 10_000))
        scratch.write(aged: 5, bytes: 100)
        scratch.write(aged: 4, bytes: 100)
        scratch.write(aged: 1, bytes: 100)

        recording.prune()

        #expect(scratch.files().count == 1)
    }

    /// The open file is the one thing a cap may not take: its unflushed readings would go with it.
    @Test func theOpenFileSurvivesACapThatWouldOtherwiseTakeIt() {
        let (scratch, writer) = recording(retention: Retention(bytes: 1))
        defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.flush()
        writer.take([reading(1, on: 1)], at: 2)
        writer.flush()

        #expect(scratch.files().count == 1)
        #expect(scratch.reports.count == 2)
    }

    @Test func switchingOnDeletesWhatAgedOutWhileItWasOff() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, retention: Retention(days: 7))
        scratch.write(aged: 30, bytes: 10)
        let writer = Recording.Writer(recording, flushingEvery: nil)

        writer.isOn = true
        // Waits for the queue the pruning was put on.
        writer.flush()

        #expect(scratch.files().isEmpty)
    }

    @Test func purgingLeavesNothingBehind() {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.flush()
        #expect(!scratch.files().isEmpty)

        writer.purge()

        #expect(scratch.files().isEmpty)
    }

    @Test func aFileOpenedAfterAPurgeRunsFromItsOwnFirstLine() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.purge()
        writer.take([reading(1, on: 1)], at: 3601)
        writer.take([reading(1, on: 1)], at: 3603)
        writer.flush()

        #expect(scratch.reports.map(\.at) == [0, 2])
        let file = try #require(scratch.files().first)
        #expect(abs(try #require(Recording.opened(from: file)).timeIntervalSinceNow) < 1)
    }

    /// A crash lands in the newest file's last line; one object per line keeps everything before
    /// it.
    @Test func aTruncatedLastLineDoesNotCostTheLinesBeforeIt() throws {
        let (scratch, writer) = recording(); defer { scratch.remove() }

        writer.take([reading(1, on: 1)], at: 1)
        writer.take([reading(1, on: 1)], at: 2)
        writer.flush()

        let file = try #require(scratch.files().first)
        let whole = try String(contentsOf: file, encoding: .utf8)
        try (whole + "{\"at\":3,\"touc").write(to: file, atomically: true, encoding: .utf8)

        #expect(scratch.reports.count == 2)
        #expect(scratch.lines().unreadable == 1)
    }

    // MARK: - What the tests are made of

    private func recording(
        retention: Retention = Retention(), clock: @escaping () -> TimeInterval = { 0 }
    ) -> (Scratch, Recording.Writer) {
        let scratch = Scratch()
        let writer = Recording.Writer(
            Recording(in: scratch.directory, retention: retention), flushingEvery: nil, clock: clock
        )
        writer.isOn = true
        return (scratch, writer)
    }

    /// A settled tap of three fingers, as a literal; the recording reads only the finger count.
    private static func aSettledTap() -> Stroke {
        Stroke(contacts: (1 ... 3).map { contact($0, slid: 0) }, tapWindowCloses: landed + Thresholds().tapWindow)
    }

    /// Three fingers that strayed, so the hand went nowhere together and nothing reads as a swipe.
    private static func aRefusal(travelling distance: Double) -> Stroke {
        Stroke(
            contacts: zip(1 ... 3, [distance, -distance, 0]).map { contact($0, slid: $1) },
            tapWindowCloses: landed + Thresholds().tapWindow
        )
    }

    private static let landed: Instant = 0
    private static let lifted: Instant = 0.070

    private static func contact(_ touch: Int, slid distance: Double) -> Contact {
        let origin = Position(x: Double(touch) * 20, y: 20)
        return Contact(
            touch: Touch(value: touch), trackpad: TrackpadNumber(value: 1),
            size: Size(millimetresWide: 156, high: 110),
            origin: origin, position: Position(x: origin.x + distance, y: origin.y),
            landed: landed, lifted: lifted, travel: Millimetres(abs(distance))
        )
    }

    /// One finger landing, staying, lifting and landing again: the shape that separates a contact
    /// from a touch, so a replay that lost the difference fails here.
    private static func aTap() -> [(Instant, [Reading])] {
        [
            (1.0, [reading(1, on: 1, phase: .began)]),
            (1.03, [reading(1, on: 1, phase: .stationary)]),
            (1.07, [reading(1, on: 1, phase: .ended)]),
            (1.2, [reading(1, on: 1, phase: .began)]),
        ]
    }
}

private func reading(
    _ touch: Int,
    on trackpad: Int = 1,
    at position: Point = Point(x: 0.5, y: 0.5),
    phase: Reading.Phase = .began
) -> Reading {
    Reading(
        identity: touch,
        trackpad: trackpad,
        position: position,
        phase: phase,
        size: Size(pointsWide: 442, pointsHigh: 312)
    )
}
