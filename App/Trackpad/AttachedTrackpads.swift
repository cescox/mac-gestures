import Observation
import Trackpads

/// The trackpads attached right now, re-read whenever one comes or goes.
@MainActor
@Observable
final class AttachedTrackpads {
    /// In no promised order: IOKit gives none, so whoever shows them sorts them.
    private(set) var trackpads: [Trackpad] = []

    @ObservationIgnored private var watch: TrackpadWatch?

    /// Watches before reading, never after: a trackpad arriving between the two would fall in
    /// the watch's unreported first pass and be missed.
    init() {
        watch = TrackpadWatch([.arrived, .departed]) { [weak self] in self?.read() }
        read()
    }

    /// Reads the registry now. Public because the watch can fail to register, and then only
    /// this keeps the list current.
    func read() {
        trackpads = Trackpad.all()
    }
}
