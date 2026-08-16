import Foundation
import Frames
import Recogniser
import Recordings
import Scoring

/// Replays a recording through the real recogniser and says what came back.
///
/// The count comes from the person who tapped, never from here: a denominator taken from the thing
/// scored would make the score a tautology.
extension Instrument {
    static func score(_ arguments: inout Arguments) {
        // Before the recording is read: a flag with no value would otherwise swallow it.
        let bursts = arguments.flag("bursts")
        guard let named = arguments.next() else { fail("score wants a recording\n\n\(usage)") }

        var thresholds = Thresholds()
        if let multi = arguments.number(of: "multi") { thresholds.multiTapInterval = multi / 1000 }
        let lines = arguments.value(of: "lines").map(lineRange)
        let fingers = arguments.integer(of: "fingers")
        let taps = arguments.integer(of: "taps")
        let count: Int? = arguments.next().map {
            guard let count = Int($0) else { fail("\($0) is not a count") }
            return count
        }
        guard arguments.unread.isEmpty else {
            fail("nothing here reads \(arguments.unread.joined(separator: " "))\n\n\(usage)")
        }

        let recording = recording(named)
        var frames: [Frame]
        do {
            frames = try recording.frames()
        } catch {
            fail("could not read \(recording.name): \(error)")
        }

        if let lines {
            guard lines.upperBound <= frames.count else {
                fail("--lines \(lines.lowerBound)-\(lines.upperBound), but \(recording.name) has \(frames.count) lines")
            }
            frames = Array(frames[(lines.lowerBound - 1)...(lines.upperBound - 1)])
        }

        let tally = Replay.tally(of: frames, thresholds: thresholds)
        switch (fingers, taps, count) {
        case let (fingers?, taps?, count?):
            print(line(scoring: Gesture(fingers: fingers, taps: taps), outOf: count,
                       in: tally, of: recording, at: thresholds))
        case (nil, nil, nil) where bursts:
            print(heading(recording, over: frames, at: thresholds))
            print("")
            print(Diagnosis.report(
                Burst.read(from: frames), tally,
                trackpads: Set(frames.map(\.trackpad.value)).count
            ).joined(separator: "\n"))
        case (nil, nil, nil):
            print(report(tally, of: recording, over: frames, at: thresholds))
        default:
            fail("a score wants all three: --fingers, --taps and a count")
        }
    }

    /// Carries the interval it was scored at, so a line lifted out of a sweep still says what it
    /// is.
    private static func line(
        scoring gesture: Gesture, outOf count: Int,
        in tally: Tally, of recording: Recording, at thresholds: Thresholds
    ) -> String {
        let recognised = tally.gestures.count { $0 == gesture }
        return String(
            format: "%@  multi %.0f ms  %@  %d / %d  %.0f%%",
            recording.name, thresholds.multiTapInterval * 1000, describe(gesture),
            recognised, count, Double(recognised) / Double(count) * 100
        )
    }

    private static func report(
        _ tally: Tally, of recording: Recording, over frames: [Frame], at thresholds: Thresholds
    ) -> String {
        var lines = [heading(recording, over: frames, at: thresholds), "", "GESTURES"]

        lines += tally.streaks.isEmpty ? ["  nothing"] : tally.streaks.map {
            "  \(describe($0.gesture))  ×\($0.times)"
        }

        lines += ["", "REFUSALS"]
        lines += tally.refusals.isEmpty ? ["  nothing"] : tally.refusals
            .map { ("  \($0.key.fingers)F \($0.key.reason)", $0.value) }
            .sorted { $0.0 < $1.0 }
            .map { "\($0.0)  ×\($0.1)" }

        let taps = tally.offeredTaps.map(\.metrics)
        guard !taps.isEmpty else { return lines.joined(separator: "\n") }

        lines += [
            "",
            "TAPS  \(tally.accepted.count) accepted, \(taps.count) at a finger count the product offers",
            spread("travel", taps.map(\.maxTravel.value), "mm",
                   against: String(format: "cap %.0f mm", thresholds.travelCap.value)),
            spread("duration", taps.map { $0.duration * 1000 }, "ms",
                   against: String(format: "window %.0f ms", thresholds.tapWindow * 1000)),
            spread("lift spread", taps.map { $0.liftSpread * 1000 }, "ms",
                   against: String(format: "window %.0f ms", thresholds.liftWindow * 1000)),
            spread("span", taps.map(\.span.value), "mm", against: ""),
        ]
        return lines.joined(separator: "\n")
    }

    private static func heading(
        _ recording: Recording, over frames: [Frame], at thresholds: Thresholds
    ) -> String {
        guard let first = frames.first, let last = frames.last else {
            return "\(recording.name)  no frames"
        }
        var seen: [TrackpadNumber: Size] = [:]
        for frame in frames where seen[frame.trackpad] == nil { seen[frame.trackpad] = frame.size }
        let trackpads = seen.sorted { $0.key.value < $1.key.value }.map {
            String(format: "trackpad %@ %.0f×%.0f mm", $0.key.description, $0.value.width, $0.value.height)
        }

        return String(
            format: "%@  %d frames  %.1f s  %@  multi %.0f ms",
            recording.name, frames.count, last.time - first.time,
            trackpads.joined(separator: "  "), thresholds.multiTapInterval * 1000
        )
    }

    private static func describe(_ gesture: Gesture) -> String {
        "\(gesture.fingers)F ×\(gesture.taps)"
    }

    /// Min to max: a median says how it usually goes, a maximum how close it came.
    private static func spread(
        _ label: String, _ values: [Double], _ unit: String, against: String
    ) -> String {
        String(
            format: "  %@%6.1f – %6.1f %@   %@",
            label.padding(toLength: 13, withPad: " ", startingAt: 0),
            values.min()!, values.max()!, unit, against
        )
    }
}
