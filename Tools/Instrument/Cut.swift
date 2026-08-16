import Foundation
import Frames
import Recordings

/// Takes a stretch of one recording out into a recording of its own.
///
/// Copies lines and never re-encodes one, so the pieces put back together are the parent again. The
/// declaration is the one line added: it names the parent, its `sha256` and the lines taken.
extension Instrument {
    static func cut(_ arguments: inout Arguments) {
        // Before the recording is read: a flag with no value would otherwise swallow it.
        let botched = arguments.flag("botched")
        guard let named = arguments.next() else { fail("cut wants a recording\n\n\(usage)") }
        guard let range = arguments.value(of: "lines").map(lineRange) else {
            fail("cut wants --lines first-last")
        }
        guard let into = arguments.value(of: "into") else { fail("cut wants --into <path>") }
        let note = arguments.value(of: "note") ?? ""
        let derived = arguments.value(of: "derived") ?? ""
        let recorded = arguments.value(of: "recorded").map(day)
        let machine = arguments.value(of: "machine")
        let established = arguments.value(of: "established").map(established)
        let claim = claim(&arguments, established: established, botched: botched)
        if case .uncounted = claim, established != nil {
            fail("--established belongs to a count, and --performed claims none")
        }
        guard arguments.unread.isEmpty else {
            fail("nothing here reads \(arguments.unread.joined(separator: " "))\n\n\(usage)")
        }
        guard !FileManager.default.fileExists(atPath: into) else {
            fail("\(into) is already there, and a recording is never written over")
        }

        let parent = recording(named)
        do {
            let lines = try parent.linesAsWritten()
            let frames = try parent.frames()
            let declared = try parent.declaration()

            guard range.upperBound <= frames.count else {
                fail("--lines \(range.lowerBound)-\(range.upperBound), but \(parent.name) has \(frames.count) frames")
            }
            let taken = Array(frames[(range.lowerBound - 1)...(range.upperBound - 1)])

            guard let recorded = recorded ?? declared?.recorded else {
                fail("\(parent.name) declares no date, so the cut wants --recorded <yyyy-mm-dd>")
            }
            guard let machine = machine ?? declared?.machine else {
                fail("\(parent.name) declares no machine, so the cut wants --machine <text>")
            }

            var trackpads: [TrackpadNumber: Size] = [:]
            for frame in taken where trackpads[frame.trackpad] == nil { trackpads[frame.trackpad] = frame.size }

            let declaration = Declaration(
                recorded: recorded,
                machine: machine,
                trackpads: trackpads
                    .sorted { $0.key.value < $1.key.value }
                    .map { Declaration.Trackpad(number: $0.key, size: $0.value) },
                seconds: (taken.last?.time ?? 0) - (taken.first?.time ?? 0),
                note: note,
                claims: [claim],
                cut: Declaration.Cut(
                    parent: parent.name,
                    sha256: try parent.sha256(),
                    lines: range,
                    derived: derived
                )
            )

            let body = lines[(range.lowerBound - 1)...(range.upperBound - 1)].joined(separator: "\n")
            try Data((body + "\n").utf8).write(to: URL(filePath: into))
            guard let writer = Recording.Writer(appendingTo: URL(filePath: into)) else {
                fail("could not write to \(into)")
            }
            writer.declare(declaration)

            print(String(
                format: "%@  %d frames  %.1f s  lines %d–%d of %@",
                into, taken.count, declaration.seconds,
                range.lowerBound, range.upperBound, parent.name
            ))
        } catch {
            fail("could not cut \(parent.name): \(error)")
        }
    }

    private static func established(_ text: String) -> Claim.Established {
        switch text {
        case "stated": .stated
        case "read-back": .readBack
        case "recalled": .recalled
        default: fail("--established wants stated, read-back or recalled, not \(text)")
        }
    }

    /// A day, which is all anyone knows about when an undeclared recording was made.
    private static func day(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        guard let date = formatter.date(from: text) else {
            fail("--recorded wants yyyy-MM-dd, not \(text)")
        }
        return date
    }
}
