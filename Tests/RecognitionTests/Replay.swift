import Foundation

import Recognition

/// A recording on disk, read back as the engine's own input.
///
/// A second reader of the wire on purpose: sharing `Recordings`' types would pull `Trackpads` and
/// AppKit into the one test target that must not see them.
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
        let text = try String(contentsOf: file, encoding: .utf8)
        var trackpads: [Int: Size] = [:]
        var events: [Event] = []

        for line in text.split(separator: "\n") {
            let read = try JSONDecoder().decode(Line.self, from: Data(line.utf8))
            if let width = read.width, let height = read.height, let trackpad = read.trackpad {
                trackpads[trackpad] = Size(millimetresWide: width, high: height)
            } else if let touches = read.touches {
                guard let trackpad = read.trackpad else { throw Unreadable.reportWithoutATrackpad }
                guard let size = trackpads[trackpad] else {
                    throw Unreadable.unstatedTrackpad(trackpad)
                }
                events.append(Event(
                    samples: try touches.map { try $0.sample(on: trackpad, size) },
                    at: Instant(read.at)
                ))
            }
        }
        return events
    }

    /// One line of a recording, told by its keys: `width` for a trackpad's size, `touches` for a
    /// report, neither for a mark, which records what the engine concluded and may not be replayed.
    /// Every line has an `at`, so one shape decodes them all.
    private struct Line: Decodable {
        let at: Double
        let width: Double?
        let height: Double?
        let trackpad: Int?
        let touches: [Touched]?

        struct Touched: Decodable {
            /// The stream's own word, never a `Touch`: a file carrying one numbering could not
            /// replay through another.
            let identity: Int
            let phase: String
            let x: Double
            let y: Double

            func sample(on trackpad: Int, _ size: Size) throws -> Sample {
                guard let phase = Self.phases[phase] else { throw Unreadable.unknownPhase(phase) }
                // Checked, not assumed: a file in millimetres, points or from the top left keeps
                // the keys but would silently put fingers where they never were.
                guard (0 ... 1).contains(x), (0 ... 1).contains(y) else {
                    throw Unreadable.positionNotNormalised(x: x, y: y)
                }
                return Sample(
                    touch: Touch(value: identity),
                    trackpad: TrackpadNumber(value: trackpad),
                    position: size.position(of: Point(x: x, y: y)),
                    phase: phase,
                    size: size
                )
            }

            /// Began, moved and stationary are all still on the glass.
            private static let phases: [String: Sample.Phase] = [
                "began": .down, "moved": .down, "stationary": .down,
                "ended": .lifted, "cancelled": .lifted,
            ]
        }
    }

    /// What a recording can hold that this cannot replay; skipping any would be a silent miscount.
    enum Unreadable: Error {
        case noSuchRecording(String)
        case noRecordings
        /// Skipping it would replay the file as no events, and silence scores as a pass.
        case reportWithoutATrackpad
        /// A touch on a trackpad whose size no line stated.
        case unstatedTrackpad(Int)
        case unknownPhase(String)
        /// A position outside the unit square, so the file is not saying what this reads it as.
        case positionNotNormalised(x: Double, y: Double)
    }
}
