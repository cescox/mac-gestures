import Foundation

import Recognition
import Recordings

/// A recording in this suite's corpus, replayed as the engine's own input.
///
/// A file is run through `Sampling`, the step the app runs, so what is scored is what the app would
/// have concluded.
enum Replay {
    struct Event {
        let samples: [Sample]
        let at: Instant
    }

    /// Every recording in the corpus, by name, read off the folder so an added one is scored; an
    /// empty folder stops the run, since scoring nothing passes every loop over it.
    static func corpus() throws -> [String] {
        let files = Bundle.module.urls(
            forResourcesWithExtension: "jsonl", subdirectory: "Recordings"
        ) ?? []
        let names = files.map { $0.deletingPathExtension().lastPathComponent }
            .filter { !$0.hasPrefix("fixture-") }
        guard !names.isEmpty else { throw Unreadable.noRecordings }
        return names.sorted()
    }

    static func of(_ recording: String) throws -> [Event] {
        guard let file = Bundle.module.url(
            forResource: recording, withExtension: "jsonl", subdirectory: "Recordings"
        ) else { throw Unreadable.noSuchRecording(recording) }
        var sampling = Sampling()
        return try Recording.Reader.events(of: file).map {
            Event(samples: sampling.samples(from: $0.readings, at: $0.at), at: $0.at)
        }
    }

    enum Unreadable: Error {
        case noSuchRecording(String)
        case noRecordings
    }
}
