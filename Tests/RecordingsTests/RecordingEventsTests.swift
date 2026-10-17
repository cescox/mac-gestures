import Foundation
import Recognition
import Recordings
import Testing

/// What a file can hold that cannot be read back; each stops the run rather than being skipped,
/// because a skipped line is a miscount nothing announces. Each file is written here as its bytes,
/// beside a valid trackpad line, so the one thing wrong is the thing the test names.
@Suite struct RecordingEventsTests {
    /// A reader that skipped what it could not place would replay such a file as no events and
    /// score a clean nothing, a pass on evidence never read.
    @Test func aReportThatNamesNoTrackpadStopsTheRun() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(
            holding: Self.trackpad,
            #"{"at":0,"touches":[{"identity":1,"phase":"began","trackpad":1,"x":0.5,"y":0.5}]}"#
        )

        #expect(throws: Recording.Unreadable.line(2, reason: "no \"trackpad\"")) {
            try Recording.events(of: file)
        }
    }

    @Test func aLineThatIsNoneOfTheShapesSaysWhy() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(holding: Self.trackpad, #"{"at":0,"colour":"red"}"#)

        let refused = #expect(throws: Recording.Unreadable.self) {
            try Recording.events(of: file)
        }

        #expect(refused == .line(
            2, reason: "none of the keys mark, width, touches, button, signal, gesture"
        ))
    }

    @Test func aLineWithTwoShapesKeysSaysWhy() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(holding: Self.trackpad, #"{"at":0,"mark":"marked","signal":"gap"}"#)

        #expect(throws: Recording.Unreadable.line(2, reason: "both the keys mark and signal")) {
            try Recording.events(of: file)
        }
    }

    /// An engine word would otherwise read as somebody pointing at that moment; the refusal says
    /// the engine's conclusions are `gesture` lines.
    @Test func aMarkSpelledWithAnEngineWordSaysWhereTheWordLives() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(holding: Self.trackpad, #"{"at":0,"fingers":3,"mark":"fired"}"#)

        #expect(throws: Recording.Unreadable.line(
            2, reason: #"a mark says "marked", not "fired": what the engine concluded is a "gesture" line"#
        )) {
            try Recording.events(of: file)
        }
    }

    @Test func aReportOnATrackpadNoLineSizedStopsTheRun() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(
            holding: Self.trackpad,
            #"{"at":0,"touches":[{"identity":1,"phase":"began","x":0.5,"y":0.5}],"trackpad":2}"#
        )

        #expect(throws: Recording.Unreadable.unstatedTrackpad(2)) {
            try Recording.events(of: file)
        }
    }

    /// A word it never wrote, or the raw form it writes a combination in, which a guessing reader
    /// would score as something nobody recorded.
    @Test(arguments: ["hovering", "raw-6"])
    func aPhaseNoLineSpellsStopsTheRun(_ phase: String) throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(
            holding: Self.trackpad,
            #"{"at":0,"touches":[{"identity":1,"phase":"\#(phase)","x":0.5,"y":0.5}],"trackpad":1}"#
        )

        #expect(throws: Recording.Unreadable.unknownPhase(phase)) {
            try Recording.events(of: file)
        }
    }

    /// Replayed as nothing, a click or a gap would go missing.
    @Test func aSignalNoLineSpellsStopsTheRun() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(holding: Self.trackpad, #"{"at":0,"signal":"woke"}"#)

        #expect(throws: Recording.Unreadable.unknownSignal("woke")) {
            try Recording.events(of: file)
        }
    }

    /// The keys hold but the file means something else; multiplied by a width it would put a finger
    /// where none was.
    @Test func aPositionThatIsNotNormalisedStopsTheRun() throws {
        let scratch = Scratch(); defer { scratch.remove() }
        let file = try scratch.file(
            holding: Self.trackpad,
            #"{"at":0,"touches":[{"identity":1,"phase":"began","x":78,"y":0.5}],"trackpad":1}"#
        )

        #expect(throws: Recording.Unreadable.positionNotNormalised(x: 78, y: 0.5)) {
            try Recording.events(of: file)
        }
    }

    private static let trackpad = #"{"at":0,"height":110,"trackpad":1,"width":156}"#
}

private extension Scratch {
    func file(holding lines: String...) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "refused.jsonl")
        try (lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}
