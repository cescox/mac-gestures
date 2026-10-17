import Foundation

import Recognition
import Recordings

/// A recording in this suite's corpus, replayed as the trackpad events it holds through
/// `Recogniser.read(_:at:)`, the call the app makes.
enum Replay {
    /// Every recording in the corpus, by name. An empty folder stops the run: scoring nothing would
    /// pass every test that loops over it.
    static func corpus() throws -> [String] {
        let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil
        )
        let names = (files ?? []).filter { $0.pathExtension == "jsonl" }
            .map { $0.deletingPathExtension().lastPathComponent }
        guard !names.isEmpty else { throw Unreadable.noRecordings }
        return names.sorted()
    }

    static func file(_ recording: String) -> URL {
        folder.appending(path: "\(recording).jsonl")
    }

    /// Read from the source tree, so the files a snapshot rewrites are the files every suite
    /// replays.
    private static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appending(path: "Recordings")

    static func of(_ recording: String) throws -> [(TrackpadEvent, at: Instant)] {
        let file = file(recording)
        guard FileManager.default.fileExists(atPath: file.path) else {
            throw Unreadable.noSuchRecording(recording)
        }
        return try Recording.events(of: file)
    }

    enum Unreadable: Error {
        case noSuchRecording(String)
        case noRecordings
    }
}

extension Recogniser {
    /// Reads those events through this engine and answers with everything it concluded, what was
    /// still owed included. `look` sees each event with the engine as it stands just before reading
    /// it.
    mutating func replay(
        _ events: [(TrackpadEvent, at: Instant)],
        look: (TrackpadEvent, Recogniser) -> Void = { _, _ in }
    ) -> [GestureEvent] {
        var concluded: [GestureEvent] = []
        for (event, at) in events {
            look(event, self)
            concluded += read(event, at: at)
        }
        return concluded + everythingStillOwed()
    }

    mutating func replay(_ recording: String) throws -> [GestureEvent] {
        replay(try Replay.of(recording))
    }
}
