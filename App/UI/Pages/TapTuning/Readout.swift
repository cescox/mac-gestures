import Foundation
import Recognition
import Trackpads
import SwiftUI

/// The line under the pad: what the engine just did, said in words. No measurement is drawn: a
/// duration means nothing to a reader who does not know the cap it is under. A count abandoned mid-
/// flight is left standing: the stream drops it without a report, and the next recognition replaces
/// it.
struct Readout: View {
    let monitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening

    /// What the line is saying. Replaced by each recognition, by `idleTimeout`, and by `listening`
    /// switching: a verdict left standing would read as current when it is not.
    @State private var statement: Statement

    /// Quick enough that the two are never both legible: a crossfade a reader can read through is a
    /// double image.
    private static let crossfades: TimeInterval = 0.12
    private static let idleTimeout: Duration = .seconds(3)

    /// Starts already disabled if `listening` is: a launch with the app off must not flash the
    /// invitation first.
    init(monitor: TrackpadMonitor, reported: Reported, listening: Listening) {
        self.monitor = monitor
        self.reported = reported
        self.listening = listening
        _statement = State(initialValue: listening.isListening ? .invitation : Self.disabled())
    }

    var body: some View {
        // Both statements share one place for the crossfade, so they must be the same size.
        ZStack {
            Line(statement: statement, deadline: { monitor.pending.map { monitor.date(of: $0.fires) } })
                // A statement developing in place keeps its `said`: no fade.
                .id(statement.said)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .animation(.easeInOut(duration: Self.crossfades), value: statement.said)
        .onChange(of: reported.count) { _, _ in
            if let outcome = reported.latest { heard(outcome) }
        }
        // Keyed to `heard`, not `said`, so drumming restarts the wait.
        .task(id: statement.heard) {
            guard !statement.reading.isStanding else { return }
            try? await Task.sleep(for: Self.idleTimeout)
            // Asked again inside: cancellation may lose the race with the switch.
            if !Task.isCancelled, listening.isListening { statement = .invitation }
        }
        // Overrides whatever the line was showing: once nothing can arrive, a stale verdict would
        // never be replaced. Re-enabling starts at the invitation.
        .onChange(of: listening.isListening) { _, isListening in
            statement = isListening ? .invitation : Self.disabled()
        }
    }

    private static func disabled() -> Statement {
        let now = Date()
        return Statement(said: now, heard: now, reading: .disabled)
    }

    /// The count so far comes from the monitor: the multi-tap rule is the engine's.
    func heard(_ outcome: Outcome) {
        statement = statement.after(outcome, pending: monitor.pending?.gesture, at: Date())
    }

    /// Not `private`, so a render test can check its height and one-line rules.
    struct Line: View {
        let statement: Statement
        /// A closure, so this view cannot hold a deadline the engine has since moved.
        let deadline: () -> Date?

        /// The circled variants: bare `checkmark` and `xmark` differ in size, so each centres at
        /// its own offset and the icon would shift between statements.
        static let check = "checkmark.circle.fill"
        static let cross = "xmark.circle.fill"

        var body: some View {
            HStack(alignment: .firstTextBaseline) {
                // No reserved icon box for standing readings: it would push the text off centre.
                if !statement.reading.isStanding {
                    icon
                }
                Text(statement.words)
                    // One line: a wrapped refusal would shift the page below.
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .fontWeight(statement.reading.isFired ? .bold : .regular)
                    .foregroundStyle(statement.reading.isStanding ? Color.secondary : Color.primary)
            }
        }

        /// The hidden symbols size the box with no stated size. The drawing is overlaid: a circle
        /// takes the whole proposed width.
        private var icon: some View {
            ZStack {
                Image(systemName: Self.check).hidden()
                Image(systemName: Self.cross).hidden()
            }
            .overlay { drawing }
        }

        /// The cross is honest because the engine publishes strictly: every refusal was a
        /// tap-length contact that strayed.
        @ViewBuilder private var drawing: some View {
            switch statement.reading {
            // Unreached: `body` skips `icon` for both kinds.
            case .invitation, .disabled:
                EmptyView()
            case .counting:
                Countdown(filled: statement.heard, deadline: deadline)
            case .fired:
                Image(systemName: Self.check).foregroundStyle(.green).fontWeight(.bold)
            case .travelled:
                Image(systemName: Self.cross).foregroundStyle(.red)
            }
        }
    }
}

/// The multi-tap interval draining in the icon's place: a full ring when the tap fills it, empty as
/// the gesture fires, closing into the check. A second tap re-stamps `filled`, so the ring refills.
private struct Countdown: View {
    let filled: Date
    /// Pulled at each draw, not taken once: the engine moves the deadline whenever a tap joins, and
    /// a copy would drain to the wrong instant.
    let deadline: () -> Date?

    private static let stroke: CGFloat = 1.5

    var body: some View {
        TimelineView(.animation) { timeline in
            Circle()
                .trim(from: 0, to: left(at: timeline.date))
                .stroke(.secondary, style: StrokeStyle(lineWidth: Self.stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(Self.stroke / 2)
        }
    }

    /// Empty at once where no deadline stands.
    private func left(at now: Date) -> CGFloat {
        guard let deadline = deadline() else { return 0 }
        let whole = deadline.timeIntervalSince(filled)
        guard whole > 0 else { return 0 }
        return CGFloat(max(0, min(1, deadline.timeIntervalSince(now) / whole)))
    }
}
