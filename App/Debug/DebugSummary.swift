import Recognition
import Trackpads

/// What the app is making of the glass, readable from the status menu: contacts counted, the last
/// gesture, the trackpads attached.
///
/// Debug scaffolding that goes as one piece, so nothing here is localised. It counts what arrives
/// rather than asking the log, which is an output.
@MainActor
final class DebugSummary {
    /// Counted for the life of the process and never reset: a launch-to-date total, not a current
    /// one.
    private var touches = 0
    /// The trackpads touches have come from, by the stream's own identity.
    private var trackpads: Set<AnyHashable> = []
    /// The last gesture recognised.
    private var lastGesture: Gesture?

    /// One trackpad event the monitor heard. A stop forgets the trackpads, so the count is of those
    /// heard since listening last started.
    func record(_ event: TrackpadEvent) {
        switch event {
        case let .touches(touches):
            self.touches += touches.count
            for touch in touches { trackpads.insert(touch.trackpad) }
        case .stopped:
            trackpads.removeAll()
        case .pressed, .released, .disconnected, .gap:
            break
        }
    }

    /// Only a gesture shows here: a tap, a click's fingers and a stroke that strayed are steps
    /// toward one.
    func record(_ event: GestureEvent) {
        if let gesture = event.fired { lastGesture = gesture }
    }

    /// What the summary has to say, as values so it can be checked without drawing anything.
    /// `state` is `Listening`'s as the menu opened, `attached` the registry as read then.
    struct Lines {
        let state: String
        let lastGesture: String?
        let trackpads: [String]
    }

    func lines(state: Listening.State, attached: [Trackpad]) -> Lines {
        Lines(
            state: line(for: state, outOf: attached.count),
            lastGesture: lastGesture.map { "Last gesture: \($0)" },
            trackpads: attached.map { trackpad in
                let transport = trackpad.transport.map { " — \($0)" } ?? ""
                return "\(trackpad.productName ?? "Trackpad")\(transport)"
            }
        )
    }

    /// The top line: what is arriving, or why nothing is. Worded from `Listening.state`, so it
    /// cannot tell a different story from the row above it. Two counts, because either alone
    /// misleads.
    private func line(for state: Listening.State, outOf attached: Int) -> String {
        // Its own literals, not the localised `Listening.State.name`: this goes as one piece.
        switch state {
        case .permissionMissing: return "No tap without the permission"
        case .switchedOff: return "Off"
        case .notStarted: return "The tap would not start"
        case .watching: break
        }
        guard touches > 0 else { return "No contacts yet" }
        return "\(touches) touches from \(trackpads.count) of \(attached) trackpad\(attached == 1 ? "" : "s")"
    }
}
