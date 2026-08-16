import Foundation
import Recogniser
import Recordings
import Scoring

/// Every claim beside what replay fires for it, with the shortfall.
///
/// Recomputed from the recordings and the real recogniser on every run, never kept: a hand-kept
/// list would drift the day a threshold moved.
extension Instrument {
    static func claims(_ arguments: inout Arguments) {
        let directory = arguments.next()
        guard arguments.unread.isEmpty else {
            fail("nothing here reads \(arguments.unread.joined(separator: " "))\n\n\(usage)")
        }

        var recordings = Recording.all
        if let directory { recordings += self.recordings(in: directory) }

        var rows: [(name: String, claim: String, fired: String)] = []
        var met = 0, short = 0, uncounted = 0, unclaimed = 0

        for recording in recordings {
            do {
                let claims = try recording.claims()
                guard !claims.isEmpty else {
                    unclaimed += 1
                    rows.append((recording.name, "claims nothing", ""))
                    continue
                }

                let tally = try Replay.tally(of: recording)
                var counts = 0
                var shortfalls = 0
                for (index, claim) in claims.enumerated() {
                    let name = index == 0 ? recording.name : ""
                    switch claim {
                    case let .counted(count):
                        counts += 1
                        let gesture = Gesture(fingers: count.fingers, taps: count.taps)
                        let fires = tally.gestures.count { $0 == gesture }
                        let shortfall = max(0, count.times - fires)
                        shortfalls += shortfall
                        rows.append((name, describe(count), String(
                            format: "%2d / %d%@", fires, count.times,
                            shortfall > 0 ? "   short \(shortfall)" : ""
                        )))
                    case let .uncounted(how):
                        rows.append((name, describe(how),
                                     String(format: "%2d offered", tally.offeredGestures.count)))
                    }
                }
                if counts == 0 { uncounted += 1 } else if shortfalls > 0 { short += 1 } else { met += 1 }
            } catch {
                fail("could not read \(recording.name): \(error)")
            }
        }

        let nameWidth = rows.map(\.name.count).max() ?? 0
        let claimWidth = rows.map(\.claim.count).max() ?? 0
        var summary = "\(recordings.count) recordings — \(met) met, \(short) short, \(uncounted) uncounted"
        if unclaimed > 0 { summary += ", \(unclaimed) claiming nothing" }

        print((
            ["CLAIMED — what each recording asserts, beside what replay fires", ""]
                + rows.map { row in
                    var line = "  \(row.name.padding(toLength: nameWidth, withPad: " ", startingAt: 0))"
                        + "   \(row.claim.padding(toLength: claimWidth, withPad: " ", startingAt: 0))"
                        + "   \(row.fired)"
                    while line.hasSuffix(" ") { line.removeLast() }
                    return line
                }
                + ["", "  \(summary)"]
        ).joined(separator: "\n"))
    }

    /// Every .jsonl in the directory, in name order: recordings that do not travel with the suite
    /// yet.
    private static func recordings(in directory: String) -> [Recording] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: URL(filePath: directory), includingPropertiesForKeys: nil
        ) else {
            fail("could not read \(directory)")
        }
        return urls.filter { $0.pathExtension == "jsonl" }
            .map(Recording.init(at:))
            .sorted { $0.name < $1.name }
    }

    private static func describe(_ counted: Claim.Counted) -> String {
        let established = switch counted.established {
        case .stated: "stated"
        case .readBack: "read-back"
        case .recalled: "recalled"
        }
        return "\(counted.fingers)F ×\(counted.taps)  \(established)\(counted.botched ? ", botched" : "")"
    }

    private static func describe(_ uncounted: Claim.Uncounted) -> String {
        switch uncounted {
        case .provocation: "provocation"
        case .stagedNormality: "staged-normality"
        case .incidental: "incidental"
        }
    }
}
