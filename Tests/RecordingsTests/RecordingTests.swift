import Foundation
import Recognition
import Testing

@testable import Recordings

/// What a recording writes and what it throws away, asserted on disk line by line. Retention is
/// checked with files dated in the past, never waited for.
@MainActor @Suite struct RecordingTests {
    // MARK: - What the file says

    @Test func everyTouchIsWrittenAsItArrived() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([
            touch(1, on: 7, at: Point(x: 0.25, y: 0.75), phase: .began),
            touch(2, on: 7, at: Point(x: 0.5, y: 0.5), phase: .stationary),
        ]), at: 10.5)
        recording.take(.touches([touch(1, on: 7, at: Point(x: 0.26, y: 0.75), phase: .cancelled)]), at: 10.6)
        recording.flush()

        let reports = scratch.reports
        #expect(reports.map(\.at) == [0, 0.1])
        #expect(reports[0].touches.map(\.phase) == ["began", "stationary"])
        #expect(reports[0].touches.map(\.x) == [0.25, 0.5])
        #expect(reports[0].touches.map(\.y) == [0.75, 0.5])
        // Stated once on a trackpad line, in millimetres rather than the points `NSTouch` reports.
        let millimetres = Size(millimetresWide: 156, high: 110)
        #expect(scratch.trackpads.count == 1)
        #expect(scratch.trackpads.map(\.width) == [Line.millimetres(millimetres.width)])
        #expect(scratch.trackpads.map(\.height) == [Line.millimetres(millimetres.height)])
        #expect(reports[1].touches.map(\.phase) == ["cancelled"])
    }

    @Test func finishingWritesWhatIsPendingBeforeReturning() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 7, at: Point(x: 0.25, y: 0.75), phase: .began)]), at: 10.5)
        recording.mark()
        recording.finish()

        #expect(scratch.reports.count == 1)
        #expect(scratch.marks.count == 1)
    }

    @Test func whatIsWrittenReplaysIntoTheContactsTheEngineReadLive() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        var live = Recogniser(thresholds: Thresholds())
        var expected: [Contact] = []
        for (time, touches) in Self.aTap() {
            _ = live.read(.touches(touches), at: time)
            expected += live.strokes.flatMap(\.contacts)
            recording.take(.touches(touches), at: time)
        }
        recording.flush()

        var replayed = Recogniser(thresholds: Thresholds())
        var replayedContacts: [Contact] = []
        for (said, at) in try scratch.events() {
            _ = replayed.read(said, at: at)
            replayedContacts += replayed.strokes.flatMap(\.contacts)
        }

        #expect(replayedContacts.count == expected.count)
        #expect(replayedContacts.map(\.id) == expected.map(\.id))
        #expect(replayedContacts.map(\.trackpad) == expected.map(\.trackpad))
        #expect(replayedContacts.map { $0.lifted == nil } == expected.map { $0.lifted == nil })
        // The tolerance is the file's own precision: size to a hundredth of a millimetre, positions
        // to five decimal places.
        let sizeDrift = zip(replayedContacts, expected).map {
            max(abs($0.size.width - $1.size.width), abs($0.size.height - $1.size.height))
        }.max() ?? 0
        let positionDrift = zip(replayedContacts, expected).map {
            max(abs($0.position.x - $1.position.x), abs($0.position.y - $1.position.y))
        }.max() ?? 0
        #expect(sizeDrift < 0.01, "the size came back \(sizeDrift) mm out")
        #expect(positionDrift < 0.01, "positions came back \(positionDrift) mm out")
    }

    @Test func aPressIsWrittenBetweenTheReportsItArrivedAmongAndReadsBack() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1), touch(2, on: 1), touch(3, on: 1)]), at: 10)
        recording.take(.pressed(Press(button: 0, clicks: 2, flags: 0)), at: 10.2)
        recording.take(.touches([touch(1, on: 1, phase: .ended)]), at: 10.3)
        recording.flush()

        let events = try scratch.events()
        #expect(events.count == 3)
        #expect(events[1].0 == .pressed(Press(button: 0, clicks: 2, flags: 0)))
        #expect(events[1].at == 0.2)
    }

    @Test func everySignalIsWrittenWhereItArrivedAndReadsBack() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }
        let signals: [TrackpadEvent] = [.released, .disconnected, .gap, .stopped]

        recording.take(.touches([touch(1, on: 1)]), at: 10)
        for (index, said) in signals.enumerated() {
            recording.take(said, at: Instant(10.1 + Double(index) / 10))
        }
        recording.flush()

        let events = try scratch.events()
        #expect(events.dropFirst().map(\.0) == signals)
        #expect(events.dropFirst().map(\.at.value) == [0.1, 0.2, 0.3, 0.4])
    }

    @Test func aPressIsNotWhatAMarkPointsAt() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 1.5)
        recording.mark()
        recording.flush()

        #expect(scratch.marks.map(\.at) == [0])
    }

    @Test func aTrackpadStatesItsSizeOnceAndBeforeItIsUsed() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: 2)
        recording.flush()

        #expect(scratch.trackpads.count == 1)
        let kinds = scratch.lines().read.map { line -> String in
            switch line {
            case .trackpad: "trackpad"
            case .touches: "touches"
            case .press: "press"
            case .signal: "signal"
            case .gestureEvent: "gesture event"
            case .mark: "mark"
            }
        }
        #expect(kinds == ["trackpad", "touches", "touches"])
    }

    @Test func eachFileRestatesEveryTrackpadItKnows() throws {
        let (scratch, recording) = switchedOn(retention: Retention(fileBytes: 300))
        defer { scratch.remove() }

        for time in stride(from: 1.0, through: 40.0, by: 1.0) {
            recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: Instant(time))
            recording.flush()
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
        let (scratch, recording) = switchedOn(retention: Retention(fileBytes: 300))
        defer { scratch.remove() }

        // Far from zero, so a file never rebased fails as loudly as one rebased against the wrong
        // origin.
        for time in stride(from: 1000.0, through: 1040.0, by: 1.0) {
            recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: Instant(time))
            recording.flush()
        }

        let files = scratch.files()
        #expect(files.count > 1)
        for file in files {
            let reports = scratch.lines(of: file).read.compactMap {
                if case let .touches(report) = $0 { report } else { nil }
            }
            #expect(reports.first?.at == 0, "\(file.lastPathComponent) does not run from its own zero")
        }
    }

    /// The stream reports a `Float` widened to a `Double`; digits past five places are the
    /// widening.
    @Test func positionsAreWrittenToFiveDecimalPlaces() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1, at: Point(x: 0.3207550048828125, y: 0.5))]), at: 1)
        recording.flush()

        let touch = try #require(scratch.reports.first?.touches.first)
        #expect(touch.x == 0.32076)
        #expect(touch.y == 0.5)
    }

    @Test func touchesAndTrackpadsAreNumberedSeparately() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 9), touch(2, on: 9)]), at: 1)
        recording.flush()

        let report = try #require(scratch.reports.first)
        #expect(report.touches.map(\.identity) == [1, 2])
        #expect(report.trackpad == 1)
    }

    @Test func twoTrackpadsInOneEventAreTwoReportsInTrackpadOrder() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 0), touch(2, on: 4), touch(3, on: 0)]), at: 1)
        recording.flush()

        let reports = scratch.reports
        #expect(reports.map(\.at) == [0, 0])
        #expect(reports.map(\.trackpad) == [1, 2])
        #expect(reports.map { $0.touches.map(\.identity) } == [[1, 3], [2]])
        #expect(scratch.trackpads.map(\.trackpad).sorted() == [1, 2])
    }

    @Test func oneIdentityAcrossTwoEventsKeepsOneNumber() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: 2)
        recording.flush()

        let reports = scratch.reports
        #expect(reports[0].touches[0].identity == reports[1].touches[0].identity)
        #expect(reports[1].touches[0].identity != reports[1].touches[1].identity)
    }

    /// No line states a date, so a cut renamed into a corpus carries none to strip.
    @Test func theOnlyWallClockARecordingHasIsItsName() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        let before = Date()
        recording.take(.touches([touch(1, on: 1)]), at: 100)
        recording.take(.touches([touch(1, on: 1)]), at: 102.5)
        recording.flush()

        let file = try #require(scratch.files().first)
        let named = try #require(Recording.Disk.opened(from: file))
        #expect(abs(named.timeIntervalSince(before)) < 1)
        #expect(scratch.reports.map(\.at) == [0, 2.5])
    }

    /// Machine uptime would otherwise be on every line of a recording and every cut taken from one.
    @Test func aFilesTimesSayNothingAboutTheMachine() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        // Six days of uptime, as on a machine left running.
        recording.take(.touches([touch(1, on: 1)]), at: 519_284.318)
        recording.take(.touches([touch(1, on: 1)]), at: 519_284.5)
        recording.flush()

        #expect(scratch.reports.map(\.at) == [0, 0.182])
        #expect(scratch.trackpads.map(\.at) == [0])
    }

    // MARK: - Finding the moment

    @Test func everyRecognitionIsWrittenAsALine() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.tapped(Self.aSettledTap(), at: 2))
        recording.take(.strayed(Self.aRefusal(travelling: 18.4), at: 3))
        recording.take(.fired(Gesture.tap(fingers: 3, count: 2), at: 4))
        recording.take(.fired(Gesture.click(fingers: 4), at: 5))
        recording.flush()

        let events = scratch.gestureEvents
        #expect(events.map(\.gesture) == ["tapped", "strayed", "fired", "fired"])
        #expect(events.map(\.at) == [1, 2, 3, 4])
        #expect(events[3].fingers == 4)
        #expect(events[1].travel == 18.4)
        #expect(events[2].fingers == 3)
        #expect(events[2].taps == 2)
        #expect(scratch.marks.isEmpty)
    }

    /// A step arrives at the report rate; the contacts that moved are already on disk.
    @Test func aMoveIsWrittenWhereItBeganAndEndedAndNeverAsItMoves() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }
        let move = Gesture.move(fingers: 3)
        let hand = Self.aSettledTap()

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.began(move, hand, by: Slide(Displacement(dx: 4, dy: 0), since: 1), at: 2))
        recording.take(.moved(move, hand.id, by: Displacement(dx: 1, dy: 0), at: 3))
        recording.take(.ended(move, hand.id, at: 4))
        recording.flush()

        #expect(scratch.gestureEvents.map(\.gesture) == ["began", "ended"])
        #expect(scratch.gestureEvents.map(\.fingers) == [3, 3])
    }

    /// A mark is a place to look, not a save: it lands on the last instant the stream mentioned.
    @Test func aManualMarkLandsAtTheLastInstantTheStreamMentionedAndSaysHowLongAfter() throws {
        var now: TimeInterval = 100
        let (scratch, recording) = switchedOn(clock: { now }); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        now = 105
        recording.take(.touches([touch(1, on: 1)]), at: 2.5)
        now = 105.43
        recording.mark()
        recording.flush()

        #expect(scratch.marks.map(\.mark) == ["marked"])
        #expect(scratch.marks.map(\.at) == [1.5])
        #expect(scratch.marks.map(\.after) == [0.43])
    }

    @Test func aMarkBeforeTheStreamHasSaidAnythingIsNotWritten() {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.mark()
        recording.flush()

        #expect(scratch.marks.isEmpty)
    }

    @Test func whatIsTakenReachesTheDiskWithoutAFlush() async throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, flushingEvery: 0.01)
        recording.isOn = true

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        // Counted in turns, not wall-clock time: the main actor can be held for seconds.
        for _ in 0 ..< 1000 where scratch.reports.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(scratch.reports.count == 1)
    }

    // MARK: - Switched off

    @Test func nothingIsWrittenWhileTheRecordingIsOff() {
        let scratch = Scratch(); defer { scratch.remove() }
        let recording = Recording(in: scratch.directory, flushingEvery: nil)

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.tapped(Self.aSettledTap(), at: 2))
        recording.flush()

        #expect(recording.bytes() == 0)
        #expect(scratch.files().isEmpty)
    }

    // MARK: - Retention

    @Test func aFileIsClosedAndAnotherOpenedOnceItPassesItsSize() {
        let (scratch, recording) = switchedOn(retention: Retention(fileBytes: 400))
        defer { scratch.remove() }

        for time in stride(from: 1.0, through: 40.0, by: 1.0) {
            recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: Instant(time))
            recording.flush()
        }

        #expect(scratch.files().count > 1)
    }

    /// A prune with a file open could delete it, dropping what is unflushed. A one-byte cap takes
    /// any file it sees.
    @Test func switchingOffAndStraightBackOnPrunesNoOpenFile() {
        let (scratch, recording) = switchedOn(retention: Retention(bytes: 1))
        defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.flush()
        #expect(scratch.reports.count == 1, "pruned while it was being written")

        recording.isOn = false
        recording.isOn = true
        recording.take(.touches([touch(1, on: 1)]), at: 2)
        recording.flush()

        #expect(scratch.files().count == 1)
        #expect(scratch.reports.count == 1, "written into a file the prune had deleted")
    }

    /// No file can be opened here, because a file sits where the directory goes.
    @Test func linesTheDiskRefusesAreWrittenAtTheNextFlush() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }
        try Data().write(to: scratch.directory)

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.flush()
        try FileManager.default.removeItem(at: scratch.directory)
        recording.take(.touches([touch(1, on: 1)]), at: 2)
        recording.flush()

        #expect(scratch.reports.map(\.at) == [0, 1])
    }

    @Test func linesTheDiskRefusesPastAFilesWorthAreDropped() throws {
        let (scratch, recording) = switchedOn(retention: Retention(fileBytes: 10))
        defer { scratch.remove() }
        try Data().write(to: scratch.directory)

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.flush()
        try FileManager.default.removeItem(at: scratch.directory)
        recording.take(.touches([touch(1, on: 1)]), at: 2)
        recording.flush()

        #expect(scratch.reports.map(\.at) == [0])
    }

    /// Deleted when the open file fills, not at the next write: pruning reads the whole directory
    /// and a write comes every second. With room kept for the open file, only an age can pass in
    /// between, and ages are counted in days.
    @Test func aFileThatAgesOutWhileRecordingGoesWhenTheOpenOneFills() throws {
        let (scratch, recording) = switchedOn(retention: Retention(days: 7, fileBytes: 1000))
        defer { scratch.remove() }
        recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: 1)
        recording.flush()
        scratch.write(aged: 30, bytes: 10)
        let aged = try #require(scratch.files().first)

        recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: 2)
        recording.flush()
        #expect(scratch.files().contains(aged), "deleted before the open file filled")

        for time in stride(from: 3.0, through: 80.0, by: 1.0) {
            recording.take(.touches([touch(1, on: 1), touch(2, on: 1)]), at: Instant(time))
            recording.flush()
        }
        #expect(scratch.files().count > 1)
        #expect(!scratch.files().contains(aged))
    }

    @Test func switchingOnDeletesWhatAgedOutWhileItWasOff() {
        let scratch = Scratch(); defer { scratch.remove() }
        scratch.write(aged: 30, bytes: 10)
        let recording = Recording(
            in: scratch.directory, retention: Retention(days: 7), flushingEvery: nil)

        recording.isOn = true
        // Waits for the queue the pruning was put on.
        recording.flush()

        #expect(scratch.files().isEmpty)
    }

    @Test func purgingLeavesNothingBehind() {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.flush()
        #expect(!scratch.files().isEmpty)

        recording.purge()

        #expect(scratch.files().isEmpty)
    }

    @Test func aFileOpenedAfterAPurgeRunsFromItsOwnFirstLine() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.purge()
        recording.take(.touches([touch(1, on: 1)]), at: 3601)
        recording.take(.touches([touch(1, on: 1)]), at: 3603)
        recording.flush()

        #expect(scratch.reports.map(\.at) == [0, 2])
        let file = try #require(scratch.files().first)
        #expect(abs(try #require(Recording.Disk.opened(from: file)).timeIntervalSinceNow) < 1)
    }

    /// A crash lands in the newest file's last line; one object per line keeps everything before
    /// it.
    @Test func aTruncatedLastLineDoesNotCostTheLinesBeforeIt() throws {
        let (scratch, recording) = switchedOn(); defer { scratch.remove() }

        recording.take(.touches([touch(1, on: 1)]), at: 1)
        recording.take(.touches([touch(1, on: 1)]), at: 2)
        recording.flush()

        let file = try #require(scratch.files().first)
        let whole = try String(contentsOf: file, encoding: .utf8)
        try (whole + "{\"at\":3,\"touc").write(to: file, atomically: true, encoding: .utf8)

        #expect(scratch.reports.count == 2)
        #expect(scratch.lines().unreadable == 1)
    }

    // MARK: - What the tests are made of

    private func switchedOn(
        retention: Retention = Retention(), clock: @escaping () -> TimeInterval = { 0 }
    ) -> (Scratch, Recording) {
        let scratch = Scratch()
        let recording = Recording(
            in: scratch.directory, retention: retention, flushingEvery: nil, clock: clock
        )
        recording.isOn = true
        return (scratch, recording)
    }

    /// A settled tap of three fingers, as a literal; the recording reads only the finger count.
    private static func aSettledTap() -> Stroke {
        Stroke(contacts: (1 ... 3).map { contact($0, slid: 0) }, tapWindowCloses: landed + Thresholds().tapWindow)
    }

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
            id: touch, trackpad: TrackpadNumber(value: 1),
            size: Size(millimetresWide: 156, high: 110),
            origin: origin, position: Position(x: origin.x + distance, y: origin.y),
            landed: landed, lifted: lifted, travel: Millimetres(abs(distance))
        )
    }

    /// Lands, stays, lifts and lands again, the shape that separates a contact from a touch, on a
    /// trackpad size no other fixture uses.
    private static func aTap() -> [(Instant, [Touch])] {
        let size = Size(millimetresWide: 120, high: 80)
        return [
            (1.0, [touch(1, on: 1, phase: .began, size: size)]),
            (1.03, [touch(1, on: 1, phase: .stationary, size: size)]),
            (1.07, [touch(1, on: 1, phase: .ended, size: size)]),
            (1.2, [touch(1, on: 1, phase: .began, size: size)]),
        ]
    }
}

private func touch(
    _ touch: Int,
    on trackpad: Int = 1,
    at position: Point = Point(x: 0.5, y: 0.5),
    phase: Touch.Phase = .began,
    size: Size = Size(millimetresWide: 156, high: 110)
) -> Touch {
    Touch(
        identity: touch,
        trackpad: trackpad,
        point: position,
        phase: phase,
        size: size
    )
}
