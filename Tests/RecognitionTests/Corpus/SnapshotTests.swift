import Foundation
import Testing

import Recognition
@testable import Recordings

/// Every gesture event the corpus concludes is pinned in its recording, so a change to the engine
/// shows as a diff of the corpus. Run with `RECORD_SNAPSHOTS=1` to rewrite the lines; a recording
/// just cut holds none and fails until they are written. Judged with the palm guard on.
@Suite struct SnapshotTests {
    @Test(arguments: try Replay.corpus())
    func aRecordingsGestureEventsAreWhatTheEngineConcludesFromIt(_ recording: String) throws {
        let file = Replay.file(recording)
        let lines = try Self.lines(of: file)
        var recogniser = Recogniser(thresholds: .guarded)
        let concluded = try recogniser.replay(recording).compactMap(Line.GestureEvent.init)

        #expect(!lines.contains { $0.isMark }, "a corpus recording holds nobody's marks")

        guard ProcessInfo.processInfo.environment["RECORD_SNAPSHOTS"] == nil else {
            try Self.write(concluded, among: lines, to: file)
            return
        }
        let recorded = lines.compactMap(\.gestureEvent)
        let first = try zip(recorded, concluded).enumerated().first { try !Self.same($0.element.0, $0.element.1) }
        let difference = try first.map {
            "event \($0.offset + 1): \(try Self.text($0.element.0)) → \(try Self.text($0.element.1))"
        }
        #expect(
            difference == nil && recorded.count == concluded.count,
            "\(recording) differs at \(difference ?? "its end: \(recorded.count) recorded, \(concluded.count) concluded")"
        )
    }

    /// One line of a file: its text exactly as on disk, and the shape it holds.
    private struct Read {
        let text: Substring
        let line: Line

        var gestureEvent: Line.GestureEvent? {
            if case let .gestureEvent(event) = line { event } else { nil }
        }

        var isMark: Bool {
            if case .mark = line { true } else { false }
        }
    }

    private static func lines(of file: URL) throws -> [Read] {
        try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
            .map { Read(text: $0, line: try Line.from(Data($0.utf8))) }
    }

    /// The file with its gesture-event lines replaced by `events`, every other line kept byte for
    /// byte.
    ///
    /// Each event sits after the last stream line stamped at or before it, never after the report
    /// that reached it: where an event lands must not move when the engine changes how it notices a
    /// deadline.
    private static func write(_ events: [Line.GestureEvent], among lines: [Read], to file: URL) throws {
        let stream = lines.filter { $0.gestureEvent == nil }
        var after = Array(repeating: [Line.GestureEvent](), count: stream.count + 1)
        var position = 0
        for event in events {
            // Placed by its written instant, so a deadline that rounds onto a report's stamp sits
            // after it.
            let at = event.running(from: Instant(0)).at
            let stamped = stream.lastIndex { $0.line.at.value <= at }.map { $0 + 1 } ?? 0
            position = max(position, stamped)
            after[position].append(event)
        }

        var written = try after[0].map(text)
        for (index, line) in stream.enumerated() {
            written.append(String(line.text))
            written += try after[index + 1].map(text)
        }
        try (written.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    private static func text(_ event: Line.GestureEvent) throws -> String {
        String(decoding: try Line.data(of: event.running(from: Instant(0))), as: UTF8.self)
    }

    /// Whether two events are the same: every field, the instant to within a microsecond, so
    /// summing the same values in another order is not a difference.
    private static func same(_ one: Line.GestureEvent, _ other: Line.GestureEvent) throws -> Bool {
        var one = one, other = other
        guard abs(one.at - other.at) < 0.000_001 else { return false }
        one.at = 0
        other.at = 0
        return try Line.data(of: one) == Line.data(of: other)
    }
}
