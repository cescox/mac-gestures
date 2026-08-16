import Foundation
import Frames
import Recordings
import Testing

/// Frames written and read back as the same frames, with the trackpad they were on, though no line
/// carries it any more.
@Suite struct WriterTests {
    @Test func framesComeBackAsTheyWentIn() throws {
        try inATemporaryFile { url in
            let written = [
                frame(at: 10.0, on: 1, [down(1, x: 0.25, y: 0.75), down(2, x: 0.5, y: 0.5)]),
                frame(at: 10.5, on: 1, [up(1, x: 0.25, y: 0.75), up(2, x: 0.5, y: 0.5)]),
            ]

            let writer = try #require(Recording.Writer(at: url))
            for frame in written { writer.write(frame) }
            writer.finish(note: "two contacts, once", claims: [])

            let read = try Recording(at: url).frames()
            #expect(read.count == written.count)
            for (a, b) in zip(written, read) {
                #expect(a.time == b.time)
                #expect(a.trackpad == b.trackpad)
                #expect(a.size.width == b.size.width)
                #expect(a.size.height == b.size.height)
                #expect(a.contacts.map(\.number) == b.contacts.map(\.number))
                #expect(a.contacts.map(\.position.x) == b.contacts.map(\.position.x))
                #expect(a.contacts.map(\.position.y) == b.contacts.map(\.position.y))
                #expect(a.contacts.map(\.phase) == b.contacts.map(\.phase))
            }
        }
    }

    @Test func everyTrackpadInTheFileIsDeclaredWithItsSize() throws {
        try inATemporaryFile { url in
            let writer = try #require(Recording.Writer(at: url))
            writer.write(frame(at: 1, on: 1, [down(1)], size: Size(millimetresWide: 157, high: 97)))
            writer.write(frame(at: 2, on: 2, [down(2)], size: Size(millimetresWide: 156, high: 110)))
            writer.finish(note: "", claims: [])

            let declared = try Recording(at: url).declaration()
            let declaration = try #require(declared)
            #expect(declaration.trackpads.map(\.number.value) == [1, 2])
            #expect(declaration.trackpads.map(\.size.width) == [157, 156])
            #expect(declaration.seconds == 1)

            let read = try Recording(at: url).frames()
            #expect(read.map(\.size.height) == [97, 110])
        }
    }

    /// Keys are sorted, so the same frames written twice are the same bytes.
    @Test func theSameFramesWriteTheSameBytes() throws {
        func lines(note: String) throws -> [String] {
            try inATemporaryFile { url in
                let writer = try #require(Recording.Writer(at: url))
                writer.write(frame(at: 1.0, on: 1, [down(2, x: 0.1, y: 0.9), down(1)]))
                writer.write(frame(at: 1.5, on: 1, [up(2, x: 0.1, y: 0.9), up(1)]))
                writer.finish(note: note, claims: [])
                // Every line but the declaration, which carries the moment it was written.
                return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").dropLast().map(String.init)
            }
        }

        let once = try lines(note: "once")
        let again = try lines(note: "and again")
        #expect(once == again)
    }

    /// Answers nil, not zero: the product's sensor, which the instrument records through, does not
    /// read `NSTouch.isResting`.
    @Test func aRecordingMadeHereCannotReportSystemResting() throws {
        try inATemporaryFile { url in
            let writer = try #require(Recording.Writer(at: url))
            writer.write(frame(at: 1, on: 1, [down(1)]))
            writer.finish(note: "", claims: [])

            #expect(try Recording(at: url).systemRestingContacts() == nil)
        }
    }

    /// A writer that dropped the claims would make every new recording inadmissible.
    @Test func theClaimsAreWrittenIntoTheDeclarationAndComeBack() throws {
        try inATemporaryFile { url in
            let claims: [Claim] = [
                .counted(.init(fingers: 3, taps: 1, times: 20, established: .stated)),
                .uncounted(.provocation),
            ]

            let writer = try #require(Recording.Writer(at: url))
            writer.write(frame(at: 1, on: 1, [down(1)]))
            writer.finish(note: "", claims: claims)

            #expect(try Recording(at: url).claims() == claims)
        }
    }
}

// MARK: - A file that goes away

private func inATemporaryFile<Result>(_ body: (URL) throws -> Result) rethrows -> Result {
    let url = URL(filePath: NSTemporaryDirectory()).appending(path: "\(UUID().uuidString).jsonl")
    defer { try? FileManager.default.removeItem(at: url) }
    return try body(url)
}

private func frame(
    at time: TimeInterval, on trackpad: Int, _ contacts: [Contact],
    size: Size = Size(millimetresWide: 157, high: 97)
) -> Frame {
    Frame(trackpad: TrackpadNumber(value: trackpad), size: size, time: time, contacts: contacts)
}

private func down(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    Contact(number: ContactNumber(value: number), position: Point(x: x, y: y), phase: .down)
}

private func up(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    Contact(number: ContactNumber(value: number), position: Point(x: x, y: y), phase: .lifted)
}
