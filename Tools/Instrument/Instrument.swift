import Foundation
import Recordings

/// The tool that produces this project's evidence and reads it back.
///
/// It reads the trackpad through the same path the product does, so the evidence has one dialect.
@main
struct Instrument {
    static let usage = """
    swift run Instrument record <path> --fingers <n> --taps <n> --times <n> [--note <text>]
    swift run Instrument record <path> --performed <how> [--note <text>]
        Writes frames from every trackpad in use until Ctrl-C, then prints what reached the
        glass beside what the recogniser made of it. The claim comes first: the recorder
        will not start without one, which is what lets it write established "stated" — a
        count stated before the hand moves is the one provenance a tool at the keyboard can
        attest.

        --fingers    with --taps and --times, the count being claimed: <times> gestures of
                     <fingers> fingers tapped <taps> times each
        --performed  how a stretch claiming nothing countable is being made: provocation,
                     staged-normality or incidental
        --note       free text, written into the recording's declaration

    swift run Instrument cut <recording> --lines <first>-<last> --into <path>
                             (--fingers <n> --taps <n> --times <n> --established <how>
                              [--botched] | --performed <how>)
                             [--note <text>] [--derived <text>]
                             [--recorded <yyyy-mm-dd>] [--machine <text>]
        Copies a stretch of a recording into one of its own, line for line, and declares
        where it came from. Where to cut is a judgement — `score --bursts` is what it is
        made against, and --derived is where it is written down. The piece claims for
        itself: a parent may hold many runs, so its claim says nothing about one stretch.

        --established  how the piece's count was established: stated before the run,
                       read-back from the frames, or recalled after it
        --botched      the run is reported botched by the person who made it, and no rate
                       may be quoted from the piece

    swift run Instrument score <recording> [--multi <ms>] [--lines <first>-<last>] [--bursts]
                                           [--fingers <n> --taps <n> <count>]
        Replays a recording and prints the tally. Given a finger count, a tap count and how
        many times the hand did it, prints a score instead — one line, which is what a sweep
        is made of.

        <recording>  a name that travels with the suite, or a path to a .jsonl file
        --multi      the multi-tap interval to score at, in milliseconds
        --lines      score only these lines of the file, counted from 1 — which is how a
                     stretch of a recording is scored without cutting it
        --bursts     every burst and every recognition in the order they happened, with the
                     lines each burst was made of — which is how a run is found in the file

    swift run Instrument claims [<directory>]
        Replays every recording that travels with the suite — and any .jsonl in <directory>
        besides — and prints each claim beside what replay fired, with the shortfall.
        Computed on every run and kept nowhere: a counted claim short of its times is work
        the recogniser still owes, and this is the list of it.
    """

    @MainActor
    static func main() {
        var arguments = Arguments(CommandLine.arguments.dropFirst())
        switch arguments.next() {
        case "record": record(&arguments)
        case "score": score(&arguments)
        case "cut": cut(&arguments)
        case "claims": claims(&arguments)
        case let other?: fail("no subcommand called \(other)\n\n\(usage)")
        case nil: fail(usage)
        }
    }

    /// Named if anything travels under that name, and a path otherwise.
    static func recording(_ argument: String) -> Recording {
        Recording.named(argument) ?? Recording(at: URL(filePath: argument))
    }

    /// `first-last`, counted from 1 and inclusive at both ends, as an editor shows lines.
    static func lineRange(_ text: String) -> ClosedRange<Int> {
        let ends = text.split(separator: "-").compactMap { Int($0) }
        guard ends.count == 2, ends[0] >= 1, ends[0] <= ends[1] else {
            fail("--lines wants first-last, counted from 1 — not \(text)")
        }
        return ends[0]...ends[1]
    }

    /// The claim stated at the command line: a count from `--fingers`, `--taps` and `--times`, or
    /// `--performed <how>`. Exactly one of the two; a recording that claims nothing is refused. How
    /// the count was established is the caller's: `record` attests "stated", a cut asks.
    static func claim(
        _ arguments: inout Arguments, established: Claim.Established?, botched: Bool
    ) -> Claim {
        let fingers = arguments.integer(of: "fingers")
        let taps = arguments.integer(of: "taps")
        let times = arguments.integer(of: "times")
        let performed = arguments.value(of: "performed")

        switch (fingers, taps, times, performed) {
        case let (fingers?, taps?, times?, nil):
            guard let established else {
                fail("a count says how it was established — --established stated, read-back or recalled")
            }
            return .counted(.init(
                fingers: fingers, taps: taps, times: times,
                established: established, botched: botched
            ))
        case let (nil, nil, nil, performed?):
            guard !botched else { fail("--botched belongs to a count, and --performed claims none") }
            return .uncounted(uncounted(performed))
        case (nil, nil, nil, nil):
            fail("a recording claims what the hand did — --fingers, --taps and --times, or --performed\n\n\(usage)")
        case (_, _, _, .some):
            fail("--performed claims nothing countable and a count claims something — one or the other")
        default:
            fail("a count wants all three: --fingers, --taps and --times")
        }
    }

    private static func uncounted(_ text: String) -> Claim.Uncounted {
        switch text {
        case "provocation": .provocation
        case "staged-normality": .stagedNormality
        case "incidental": .incidental
        default: fail("--performed wants provocation, staged-normality or incidental, not \(text)")
        }
    }
}
