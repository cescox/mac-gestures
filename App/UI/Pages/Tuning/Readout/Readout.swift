import Foundation
import Recognition
import Trackpads
import SwiftUI

/// The line under the pad: what the engine just did, as a sentence. It shows how far a refused
/// tap's finger moved. A count abandoned mid-flight is left standing: the stream drops it
/// without a report, and the next recognition replaces it.
struct Readout: View {
    @Environment(TrackpadMonitor.self) private var monitor
    @Environment(GestureHistory.self) private var history
    @Environment(Listening.self) private var listening

    /// Nil only until the line first appears. Replaced by each recognition, `idleTimeout` and
    /// `listening`.
    @State private var told: Statement?

    /// Short enough that the two statements are never both legible.
    private static let crossfades: TimeInterval = 0.12
    private static let idleTimeout: Duration = .seconds(3)

    /// Circled, since bare `checkmark` and `xmark` differ in size and the icon would shift between
    /// statements.
    static let check = "checkmark.circle.fill"
    static let cross = "xmark.circle.fill"

    private var statement: Statement {
        told ?? opening
    }

    /// Pinned as the line appears; a later switch then crossfades instead of rewriting in place.
    private var opening: Statement {
        Statement.opening(unavailable: unavailable)
    }

    private var isSaidAbove: Bool {
        StatusBanner.Kind(listening.state) != nil
    }

    /// Why the app is not reading the trackpad yet, nil while it is. Nil too while the banner above
    /// says why, which the readout leaves to it.
    private var unavailable: String? {
        listening.state == .notStarted ? Self.starting : nil
    }

    static var starting: String {
        String(
            localized: "\(Bundle.main.name) is starting…",
            comment: """
                Tuning's readout while the app is switched on and allowed but its trackpad tap \
                has not started yet; it retries by itself. %@ is the app's name.
                """)
    }

    var body: some View {
        // Both statements share one place for the crossfade, so they must be the same size.
        ZStack {
            StatementLabel(statement: statement, deadline: { monitor.pending.map { monitor.date(of: $0.fires) } })
                // A statement developing in place keeps its `said`: no fade.
                .id(statement.said)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        // The banner above says it. Kept for its height, so the page does not move as the banner
        // comes and goes.
        .opacity(isSaidAbove ? 0 : 1)
        .accessibilityHidden(isSaidAbove)
        .animation(.easeInOut(duration: Self.crossfades), value: statement.said)
        .onAppear { told = told ?? opening }
        // Every event that arrived together: one read can conclude a count and the tap displacing
        // it.
        .onGestureEvents(from: history) { heard($0) }
        // Keyed to `heard`, not `said`, so drumming restarts the wait.
        .task(id: statement.heard) {
            guard !statement.kind.isStanding else { return }
            try? await Task.sleep(for: Self.idleTimeout)
            // Asked again inside: cancellation may lose the race with the switch.
            if !Task.isCancelled {
                told = statement.afterSilence(isListening: listening.isListening, at: Date())
            }
        }
        .onChange(of: unavailable) { _, unavailable in
            told = statement.afterSwitching(unavailable: unavailable, at: Date())
        }
    }

    /// The count so far comes from the monitor: the multi-tap rule is the engine's.
    private func heard(_ events: [GestureEvent]) {
        told = statement.after(events, pending: monitor.pending?.gesture, at: Date())
    }

    /// Not `private`, so a render test can check its height and one-line rules.
    struct StatementLabel: View {
        let statement: Statement
        /// A closure, so this view cannot hold a deadline the engine has since moved.
        let deadline: () -> Date?

        var body: some View {
            HStack(alignment: .firstTextBaseline) {
                // No reserved icon box for standing readings: it would push the text off centre.
                if !statement.kind.isStanding {
                    icon
                }
                Text(statement.sentence)
                    // One line: a wrapped refusal would shift the page below.
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .fontWeight(statement.kind.isFired ? .bold : .regular)
                    .foregroundStyle(statement.kind.isStanding ? Color.secondary : Color.primary)
            }
        }

        /// The hidden symbols size the box with no stated size. The drawing is overlaid: a circle
        /// takes the whole proposed width.
        private var icon: some View {
            ZStack {
                Image(systemName: Readout.check).hidden()
                Image(systemName: Readout.cross).hidden()
            }
            .overlay { drawing }
        }

        /// The cross is honest because the engine publishes strictly: every refusal was a
        /// tap-length contact that strayed.
        @ViewBuilder private var drawing: some View {
            switch statement.kind {
            // Unreached: `body` skips `icon` for both kinds.
            case .invitation, .disabled:
                EmptyView()
            case .counting:
                // A view per tap, so a second tap refills instead of sliding up from the drain.
                Countdown(filled: statement.heard, deadline: deadline)
                    .id(statement.heard)
            case .fired:
                Image(systemName: Readout.check).foregroundStyle(.green).fontWeight(.bold)
            case .strayed:
                Image(systemName: Readout.cross).foregroundStyle(.red)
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
