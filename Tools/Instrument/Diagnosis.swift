import Foundation
import Frames
import Recogniser
import Recordings
import Scoring

/// What reached the glass, beside what the recogniser made of it.
///
/// Shared by `record` and `score`: reading a live run one way and a replayed one another is how a
/// botched run survives unnoticed.
enum Diagnosis {
    static func report(_ bursts: [Burst], _ tally: Tally, trackpads: Int) -> [String] {
        var lines = ["GLASS — what reached the trackpad, with no recogniser involved"]
        lines += streaks(of: bursts, across: trackpads)
        lines += ["", "RECOGNISER"] + streaks(of: tally)
        guard !bursts.isEmpty || !tally.recognitions.isEmpty else { return lines }
        return lines + ["", sideBySide(bursts, tally)]
    }

    static func streaks(of bursts: [Burst], across trackpads: Int) -> [String] {
        guard !bursts.isEmpty else { return ["  nothing"] }

        var lines: [String] = []
        var run = (trackpad: bursts[0].trackpad, contacts: bursts[0].contacts, times: 0)
        func flush() {
            let pad = trackpads > 1 ? "\(run.trackpad.description)  " : ""
            lines.append("  \(pad)\(run.contacts) contact\(run.contacts == 1 ? " " : "s")  ×\(run.times)")
        }
        for burst in bursts {
            if burst.contacts == run.contacts, burst.trackpad == run.trackpad {
                run.times += 1
            } else {
                flush()
                run = (burst.trackpad, burst.contacts, 1)
            }
        }
        flush()
        return lines
    }

    static func streaks(of tally: Tally) -> [String] {
        tally.streaks.isEmpty
            ? ["  nothing"]
            : tally.streaks.map { "  \($0.gesture.fingers)F ×\($0.gesture.taps)  ×\($0.times)" }
    }

    /// Burst lines locate a run in the file; the silence before each is where a cut can honestly
    /// go.
    static func sideBySide(_ bursts: [Burst], _ tally: Tally) -> String {
        let start = bursts.first?.began ?? tally.recognitions.first?.time ?? 0
        var rows: [(at: TimeInterval, line: String)] = []

        var previous: TimeInterval?
        for burst in bursts {
            let silence = previous.map { String(format: "%6.2f s", burst.began - $0) } ?? "       ·"
            previous = burst.ended
            rows.append((burst.began, String(
                format: "%6d–%-5d %+8.3f %@  %@ %d contact%@ %5.0f ms",
                burst.frames.lowerBound + 1, burst.frames.upperBound + 1, burst.began - start,
                silence, burst.trackpad.description,
                burst.contacts, burst.contacts == 1 ? " " : "s", burst.duration * 1000
            )))
        }

        let indent = String(repeating: " ", count: 12)
        for recognition in tally.recognitions {
            rows.append((recognition.time, String(
                format: "%@ %+8.3f %@%@", indent, recognition.time - start,
                String(repeating: " ", count: 12), describe(recognition)
            )))
        }

        return (["      lines      time  silence   glass  |  recogniser"]
            + rows.sorted { $0.at < $1.at }.map(\.line)).joined(separator: "\n")
    }

    private static func describe(_ recognition: Recognition) -> String {
        switch recognition.outcome {
        case let .tapAccepted(metrics, _):
            String(format: "tap %dF  travel %.1f mm  lift %.0f ms",
                   metrics.fingers, metrics.maxTravel.value, metrics.liftSpread * 1000)
        case let .tapRefused(metrics, reason):
            "refused \(metrics.fingers)F  \(reason)"
        case let .gesture(gesture):
            "\(gesture.fingers)F ×\(gesture.taps)"
        }
    }
}
