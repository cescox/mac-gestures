import Foundation
import Testing

import Recognition

@testable import Recordings

/// The shape a recording has on disk, checked line by line rather than through `Recording`. The six
/// shapes are told apart by a key each has and the others do not; nothing tags a line with its
/// kind.
@Suite struct LineTests {
    /// A phase the file cannot say back is a decision baked in at recording, which no reading can
    /// undo.
    @Test(arguments: [
        Touch.Phase.began, .moved, .stationary, .ended, .cancelled,
    ])
    func everyPhaseTheStreamReportsSurvivesALine(phase: Touch.Phase) throws {
        let written = Line.Touches(
            at: 1, trackpad: 1,
            touches: [Line.Touches.Touch(
                identity: 1, phase: Line.word(for: phase), x: 0.5, y: 0.5
            )]
        )

        let read = try Line.from(Line.data(of: written))

        guard case let .touches(back) = read else { Issue.record("not a report"); return }
        #expect(Line.phase(from: back.touches[0].phase) == phase)
    }

    /// The raw value is kept rather than rounded to the nearest single phase, and not read back: a
    /// reader that guessed would score something nobody recorded.
    @Test func aPhaseThatIsNotOneOfTheFiveKeepsItsRawValueAndIsNotReadBack() {
        let both: Touch.Phase = [.began, .ended]

        #expect(Line.word(for: both) == "raw-9")
        #expect(Line.phase(from: "raw-9") == nil)
    }

    @Test func aLineIsToldApartByAKeyItHasAndTheOthersDoNot() throws {
        let trackpad = try Line.data(of: Line.Trackpad(at: 1, height: 110, trackpad: 1, width: 156))
        let report = try Line.data(of: Line.Touches(at: 1, trackpad: 1, touches: []))
        let press = try Line.data(of: Line.Press(at: 1, button: 0, clicks: 1, flags: 0))
        let signal = try Line.data(of: Line.Signal(at: 1, signal: "released"))
        let gestureEvent = try Line.data(of: Line.GestureEvent(at: 1, gesture: "tapped", fingers: 3))
        let mark = try Line.data(of: Line.Mark(at: 1, mark: "marked", after: 0.2))

        #expect(isTrackpad(try Line.from(trackpad)))
        #expect(isTouches(try Line.from(report)))
        #expect(isPress(try Line.from(press)))
        #expect(isSignal(try Line.from(signal)))
        #expect(isGestureEvent(try Line.from(gestureEvent)))
        #expect(isMark(try Line.from(mark)))
    }

    @Test func aPressReadsBackWhereItCameFrom() throws {
        let sourced = Press(
            button: 0, clicks: 1, flags: 0, pressure: 0.5, subtype: 3, sourceProcess: 0,
            sourceState: 1, sourceUserData: 7)
        #expect(Press(Line.Press(sourced, at: Instant(2))) == sourced)

        let older = try Line.from(Data(#"{"at":4,"button":0,"clicks":1,"flags":0}"#.utf8))
        guard case let .press(line) = older else { Issue.record("not a press"); return }
        #expect(Press(line) == Press(button: 0, clicks: 1, flags: 0))
    }

    /// The two switches must read each other backwards; an event carrying more than its instant has
    /// no signal.
    @Test func everySignalsWordReadsBackAsItsEvent() {
        let signals: [TrackpadEvent] = [.released, .disconnected, .gap, .stopped]

        #expect(signals.map { Line.signal(for: $0).flatMap(Line.event(fromSignal:)) } == signals)
        #expect(Line.signal(for: .touches([])) == nil)
        #expect(Line.signal(for: .pressed(Press(button: 0, clicks: 1, flags: 0))) == nil)
        #expect(Line.event(fromSignal: "pressed") == nil)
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

        let report = try Line.data(of: Line.Touches(
            at: 1.5, trackpad: 1,
            touches: [Line.Touches.Touch(identity: 2, phase: "began", x: 0.5, y: 0.25)]
        ))
        // The trackpad is the report's, once, rather than a field on every touch.
        #expect(String(decoding: report, as: UTF8.self) == #"""
        {"at":1.5,"touches":[{"identity":2,"phase":"began","x":0.5,"y":0.25}],"trackpad":1}
        """#)

        let tap = try Line.data(of: Line.GestureEvent(at: 2, gesture: "fired", fingers: 3, taps: 2))
        #expect(String(decoding: tap, as: UTF8.self) == #"""
        {"at":2,"fingers":3,"gesture":"fired","taps":2}
        """#)

        let swipe = try Line.data(of: Line.GestureEvent(
            at: 2.5, gesture: "fired", fingers: 3, direction: "left"
        ))
        #expect(String(decoding: swipe, as: UTF8.self) == #"""
        {"at":2.5,"direction":"left","fingers":3,"gesture":"fired"}
        """#)

        let stray = try Line.data(of: Line.GestureEvent(at: 2.75, gesture: "strayed", travel: 4.2))
        #expect(String(decoding: stray, as: UTF8.self) == #"""
        {"at":2.75,"gesture":"strayed","travel":4.2}
        """#)

        let marked = try Line.data(of: Line.Mark(at: 3, mark: "marked", after: 0.43))
        #expect(String(decoding: marked, as: UTF8.self) == #"""
        {"after":0.43,"at":3,"mark":"marked"}
        """#)

        let press = try Line.data(of: Line.Press(at: 4, button: 0, clicks: 1, flags: 256))
        #expect(String(decoding: press, as: UTF8.self) == #"""
        {"at":4,"button":0,"clicks":1,"flags":256}
        """#)

        // A press macOS makes for Tap to Click and a press of the button may differ only here.
        let sourced = try Line.data(of: Line.Press(
            at: 4, button: 0, clicks: 1, flags: 256, pressure: 1, subtype: 3, sourceProcess: 0,
            sourceState: 1, sourceUserData: 0))
        #expect(String(decoding: sourced, as: UTF8.self) == #"""
        {"at":4,"button":0,"clicks":1,"flags":256,"pressure":1,"sourceProcess":0,"sourceState":1,"sourceUserData":0,"subtype":3}
        """#)

        // The events that carry nothing but their instant share one shape.
        let signal = try Line.data(of: Line.Signal(at: 5, signal: "released"))
        #expect(String(decoding: signal, as: UTF8.self) == #"""
        {"at":5,"signal":"released"}
        """#)
        #expect(
            [TrackpadEvent.released, .disconnected, .gap, .stopped]
                .map(Line.signal(for:)) == ["released", "disconnected", "gap", "stopped"]
        )

        // `word(for:)` and `phase(from:)` are a pair, so a round trip through both survives a
        // rename.
        #expect(
            [Touch.Phase.began, .moved, .stationary, .ended, .cancelled].map(Line.word(for:))
                == ["began", "moved", "stationary", "ended", "cancelled"]
        )
    }

    private func isTrackpad(_ line: Line) -> Bool {
        if case .trackpad = line { true } else { false }
    }

    private func isTouches(_ line: Line) -> Bool {
        if case .touches = line { true } else { false }
    }

    private func isPress(_ line: Line) -> Bool {
        if case .press = line { true } else { false }
    }

    private func isSignal(_ line: Line) -> Bool {
        if case .signal = line { true } else { false }
    }

    private func isGestureEvent(_ line: Line) -> Bool {
        if case .gestureEvent = line { true } else { false }
    }

    private func isMark(_ line: Line) -> Bool {
        if case .mark = line { true } else { false }
    }
}
