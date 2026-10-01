import Foundation
import Testing

import Recognition

@testable import Recordings

/// The shape a recording has on disk, checked at the wire rather than through the writer. The
/// shapes are told apart by a key each has and the others do not; nothing tags a line with its
/// kind.
@Suite struct LineTests {
    /// A phase the file cannot say back is a decision baked in at recording, which no reading can
    /// undo.
    @Test(arguments: [
        Reading.Phase.began, .moved, .stationary, .ended, .cancelled,
    ])
    func everyPhaseTheStreamReportsSurvivesTheWire(phase: Reading.Phase) throws {
        let written = Line.Report(
            at: 1, trackpad: 1,
            touches: [Line.Report.Touch(
                identity: 1, phase: Line.word(for: phase), x: 0.5, y: 0.5
            )]
        )

        let read = try Line.from(Line.data(of: written))

        guard case let .report(back) = read else { Issue.record("not a report"); return }
        #expect(Line.phase(from: back.touches[0].phase) == phase)
    }

    /// The raw value is kept rather than rounded to the nearest single phase, and not read back: a
    /// reader that guessed would score something nobody recorded.
    @Test func aPhaseThatIsNotOneOfTheFiveKeepsItsRawValueAndIsNotReadBack() {
        let both: Reading.Phase = [.began, .ended]

        #expect(Line.word(for: both) == "raw-9")
        #expect(Line.phase(from: "raw-9") == nil)
    }

    @Test func aLineIsToldApartByAKeyItHasAndTheOthersDoNot() throws {
        let trackpad = try Line.data(of: Line.Trackpad(at: 1, height: 110, trackpad: 1, width: 156))
        let report = try Line.data(of: Line.Report(at: 1, trackpad: 1, touches: []))
        let mark = try Line.data(of: Line.Mark(at: 1, mark: "marked", after: 0.2))
        let press = try Line.data(of: Line.Press(at: 1, button: 0, clicks: 1, flags: 0))

        #expect(isTrackpad(try Line.from(trackpad)))
        #expect(isReport(try Line.from(report)))
        #expect(isMark(try Line.from(mark)))
        #expect(isPress(try Line.from(press)))
    }

    /// Every shape's bytes in full, written out rather than round-tripped: a round trip renames
    /// both sides at once and stays green, while a renamed key would make every new recording
    /// unreadable with the old corpus still passing. Sorted keys keep a recording diffable.
    @Test func everyShapeIsWrittenExactly() throws {
        let trackpad = try Line.data(of: Line.Trackpad(
            at: 1, height: 110, trackpad: 1, width: 156
        ))
        #expect(String(decoding: trackpad, as: UTF8.self) == #"""
        {"at":1,"height":110,"trackpad":1,"width":156}
        """#)

        let report = try Line.data(of: Line.Report(
            at: 1.5, trackpad: 1,
            touches: [Line.Report.Touch(identity: 2, phase: "began", x: 0.5, y: 0.25)]
        ))
        // The trackpad is the report's, once, rather than a field on every touch.
        #expect(String(decoding: report, as: UTF8.self) == #"""
        {"at":1.5,"touches":[{"identity":2,"phase":"began","x":0.5,"y":0.25}],"trackpad":1}
        """#)

        let mark = try Line.data(of: Line.Mark(at: 2, mark: "gesture", fingers: 3, taps: 2))
        #expect(String(decoding: mark, as: UTF8.self) == #"""
        {"at":2,"fingers":3,"mark":"gesture","taps":2}
        """#)

        let swipe = try Line.data(of: Line.Mark(
            at: 2.5, mark: "gesture", fingers: 3, direction: "left"
        ))
        #expect(String(decoding: swipe, as: UTF8.self) == #"""
        {"at":2.5,"direction":"left","fingers":3,"mark":"gesture"}
        """#)

        let marked = try Line.data(of: Line.Mark(at: 3, mark: "marked", after: 0.43))
        #expect(String(decoding: marked, as: UTF8.self) == #"""
        {"after":0.43,"at":3,"mark":"marked"}
        """#)

        let press = try Line.data(of: Line.Press(at: 4, button: 0, clicks: 1, flags: 256))
        #expect(String(decoding: press, as: UTF8.self) == #"""
        {"at":4,"button":0,"clicks":1,"flags":256}
        """#)

        // `word(for:)` and `phase(from:)` are a pair, so a round trip through both survives a
        // rename.
        #expect(
            [Reading.Phase.began, .moved, .stationary, .ended, .cancelled].map(Line.word(for:))
                == ["began", "moved", "stationary", "ended", "cancelled"]
        )
    }

    private func isTrackpad(_ line: Line) -> Bool {
        if case .trackpad = line { true } else { false }
    }

    private func isReport(_ line: Line) -> Bool {
        if case .report = line { true } else { false }
    }

    private func isPress(_ line: Line) -> Bool {
        if case .press = line { true } else { false }
    }

    private func isMark(_ line: Line) -> Bool {
        if case .mark = line { true } else { false }
    }
}
