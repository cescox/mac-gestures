import Foundation
import Recognition
import Trackpads
import SwiftUI

/// The line under the pad: what the engine just did, said in words. No measurement is drawn: a
/// duration means nothing to a reader who does not know the cap it is under. A count abandoned mid-
/// flight is left standing: the stream drops it without a report, and the next recognition replaces
/// it.
struct Readout: View {
    @Environment(TrackpadMonitor.self) private var monitor
    @Environment(Reported.self) private var reported
    @Environment(Listening.self) private var listening

    /// Nil only until the line first appears. Replaced by each recognition, `idleTimeout` and
    /// `listening`.
    @State private var told: Statement?

    /// Short enough that the two statements are never both legible. Shared with onboarding.
    static let crossfades: TimeInterval = 0.12
    static let idleTimeout: Duration = .seconds(3)

    private var statement: Statement {
        told ?? opening
    }

    /// Pinned as the line appears; a later switch then crossfades instead of rewriting in place.
    private var opening: Statement {
        Statement(
            said: .distantPast, heard: .distantPast,
            reading: listening.isListening ? .invitation : .disabled)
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
        .onAppear { told = told ?? opening }
        .onChange(of: reported.count) { _, _ in
            if let outcome = reported.latest { heard(outcome) }
        }
        // Keyed to `heard`, not `said`, so drumming restarts the wait.
        .task(id: statement.heard) {
            guard !statement.reading.isStanding else { return }
            try? await Task.sleep(for: Self.idleTimeout)
            // Asked again inside: cancellation may lose the race with the switch.
            if !Task.isCancelled, listening.isListening { told = .invitation }
        }
        // Overrides whatever the line was showing: once nothing can arrive, a stale verdict would
        // never be replaced. Re-enabling starts at the invitation.
        .onChange(of: listening.isListening) { _, isListening in
            told = isListening ? .invitation : Self.disabled()
        }
    }

    private static func disabled() -> Statement {
        let now = Date()
        return Statement(said: now, heard: now, reading: .disabled)
    }

    /// The count so far comes from the monitor: the multi-tap rule is the engine's.
    func heard(_ outcome: Outcome) {
        told = statement.after(outcome, pending: monitor.pending?.gesture, at: Date())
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
                // A view per tap, so a second tap refills instead of sliding up from the drain.
                Countdown(filled: statement.heard, deadline: deadline)
                    .id(statement.heard)
            case .fired:
                Image(systemName: Self.check).foregroundStyle(.green).fontWeight(.bold)
            case .travelled:
                Image(systemName: Self.cross).foregroundStyle(.red)
            }
        }
    }
}

/// The multi-tap interval draining in the icon's place. A second tap re-stamps `filled` and
/// replaces the ring, so the refill is instant.
private struct Countdown: View {
    let filled: Date
    /// Read as the ring is filled: the engine moves it whenever a tap joins.
    let deadline: () -> Date?

    private static let stroke: CGFloat = 1.5

    @State private var left: CGFloat = 1

    var body: some View {
        Circle()
            .trim(from: 0, to: left)
            .stroke(.secondary, style: StrokeStyle(lineWidth: Self.stroke, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .padding(Self.stroke / 2)
            .task { drain() }
    }

    /// Empty at once where no deadline stands.
    private func drain() {
        guard let deadline = deadline(), deadline.timeIntervalSince(filled) > 0 else {
            left = 0
            return
        }
        withAnimation(.linear(duration: max(0, deadline.timeIntervalSinceNow))) { left = 0 }
    }
}
