import Foundation
import Recognition

public extension Recording {
    /// The trackpad events `file` recorded, in order, ready for `Recogniser.read(_:at:)`.
    /// Gesture events are skipped, since replaying them hands the engine its own answers; marks
    /// only point at a moment.
    nonisolated static func events(of file: URL) throws -> [(TrackpadEvent, at: Instant)] {
        let text = try String(contentsOf: file, encoding: .utf8)
        var sizes: [Int: Size] = [:]
        var events: [(TrackpadEvent, at: Instant)] = []

        for (number, text) in text.split(separator: "\n", omittingEmptySubsequences: false)
            .enumerated() {
            if text.isEmpty { continue }
            let line: Line
            do {
                line = try Line.from(Data(text.utf8))
            } catch {
                throw Unreadable.line(number + 1, reason: Self.reason(error))
            }
            switch line {
            case let .trackpad(trackpad):
                sizes[trackpad.trackpad] = Size(trackpad)
            case let .touches(line):
                guard let size = sizes[line.trackpad] else {
                    throw Unreadable.unstatedTrackpad(line.trackpad)
                }
                events.append((.touches(try line.touches(on: size)), at: Instant(line.at)))
            case let .press(press):
                events.append((.pressed(Press(press)), at: Instant(press.at)))
            case let .signal(signal):
                events.append((try TrackpadEvent(signal), at: Instant(signal.at)))
            case .gestureEvent, .mark:
                break
            }
        }
        return events
    }

    /// What a file can hold that cannot be replayed. Each stops the run: skipped, it would be a
    /// silent miscount.
    enum Unreadable: Error, Equatable {
        /// A line that is none of the shapes, by its number from one, and what was wrong with it.
        case line(Int, reason: String)
        /// A touch on a trackpad whose size no line stated.
        case unstatedTrackpad(Int)
        /// A phase that is none of those the stream reports.
        case unknownPhase(String)
        /// A signal that is none of those a line spells.
        case unknownSignal(String)
        /// A position outside the unit square, so the file is not saying what this reads it as.
        case positionNotNormalised(x: Double, y: Double)
    }

    /// A decoding error in the file's terms: the key, and what was wrong with it.
    private nonisolated static func reason(_ error: any Error) -> String {
        guard let error = error as? DecodingError else { return String(describing: error) }
        func path(_ keys: [any CodingKey]) -> String {
            keys.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" }
                .joined().trimmingPrefix(".").description
        }
        switch error {
        case let .keyNotFound(key, context):
            return "no \"\(path(context.codingPath + [key]))\""
        case let .valueNotFound(_, context):
            return "\"\(path(context.codingPath))\" is null"
        case let .typeMismatch(type, context):
            return "\"\(path(context.codingPath))\" is not a \(type)"
        case let .dataCorrupted(context):
            return context.debugDescription
        @unknown default:
            return String(describing: error)
        }
    }
}
