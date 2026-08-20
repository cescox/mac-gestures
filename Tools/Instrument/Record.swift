import Foundation
import Frames
import Recogniser
import Recordings
import Scoring
import TrackpadSensor

/// Records frames from every trackpad in use, and says what happened when it stops.
///
/// The claim comes first and is established as "stated": only a count given before the hand moves
/// can be attested here. It reads through the product's own sensor path, so numbering matches.
extension Instrument {
    @MainActor
    static func record(_ arguments: inout Arguments) {
        guard let path = arguments.next() else { fail("record wants a path to write\n\n\(usage)") }
        let note = arguments.value(of: "note") ?? ""
        let claim = claim(&arguments, established: .stated, botched: false)
        guard arguments.unread.isEmpty else {
            fail("nothing here reads \(arguments.unread.joined(separator: " "))\n\n\(usage)")
        }

        guard InputMonitoring.isGranted else {
            InputMonitoring.request()
            fail("""
            Input Monitoring is not granted yet.

            A prompt should have appeared. Grant it to the terminal you are typing in — not to
            the binary — then quit that terminal completely and open it again.
            """)
        }

        // Never written over: a tapping session cannot be performed again.
        guard !FileManager.default.fileExists(atPath: path) else {
            fail("\(path) is already there, and a recording is never written over")
        }
        guard let writer = Recording.Writer(at: URL(filePath: path)) else {
            fail("could not write to \(path)")
        }

        let recorder = Recorder(writing: writer, note: note, claim: claim)
        let sensor = TrackpadSensor(
            report: { recorder.take($0) },
            notice: { recorder.take($0) }
        )
        guard sensor.start() else {
            fail("""
            Could not create the event tap.

            This is what to expect when Input Monitoring is granted to a different process
            than the one running. Grant it to the terminal you are typing in, quit that
            terminal completely, and open it again.
            """)
        }

        // The default handler would end the process before anything was declared or reported.
        signal(SIGINT, SIG_IGN)
        let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        interrupt.setEventHandler {
            MainActor.assumeIsolated {
                print(recorder.finish())
                exit(0)
            }
        }
        interrupt.resume()

        print("""
        recording to \(path) — Ctrl-C to stop

        Nothing is printed while it runs, deliberately: tapping against a live reading makes
        the run a rehearsal against the recogniser, and the rhythm is what is being recorded.
        """)
        CFRunLoopRun()
    }
}

/// Keeps every frame it writes, so the run can be read back the moment it ends, while the person
/// who tapped is still there to judge it.
@MainActor
final class Recorder {
    private let writer: Recording.Writer
    private let note: String
    private let claim: Claim
    private var frames: [Frame] = []
    private var notices: [Notice] = []
    private var announced = false
    private var finished = false

    init(writing writer: Recording.Writer, note: String, claim: Claim) {
        self.writer = writer
        self.note = note
        self.claim = claim
    }

    func take(_ frame: Frame) {
        if !announced {
            announced = true
            print("receiving frames")
        }
        frames.append(frame)
        writer.write(frame)
    }

    /// Kept and reported at the end: a notice while tapping is a live reading.
    func take(_ notice: Notice) {
        notices.append(notice)
    }

    /// Declares the recording, then reports it, once: a second Ctrl-C must not declare it twice.
    func finish() -> String {
        guard !finished else { return "" }
        finished = true

        let declaration = writer.finish(note: note, claims: [claim])
        let bursts = Burst.read(from: frames)
        let tally = Replay.tally(of: frames)

        var report = ["", Self.heading(declaration, frames: frames.count)]
        if !notices.isEmpty {
            report += ["", "THE SOURCE SAID"] + notices.map { "  \($0)" }
        }
        report += [""] + Diagnosis.report(bursts, tally, trackpads: declaration.trackpads.count)
        return report.joined(separator: "\n")
    }

    private static func heading(_ declaration: Declaration, frames: Int) -> String {
        let trackpads = declaration.trackpads.map {
            String(format: "trackpad %@ %.0f×%.0f mm", $0.number.description, $0.size.width, $0.size.height)
        }
        return String(
            format: "%d frames  %.1f s  %@  %@",
            frames, declaration.seconds,
            trackpads.isEmpty ? "no trackpad" : trackpads.joined(separator: "  "),
            declaration.machine
        )
    }
}
