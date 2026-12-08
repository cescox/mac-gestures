import Foundation

/// System Settings' window as the permission panel follows it, look by look: where it has come to
/// rest, and whether it is still worth waiting for while it is not in front.
struct SystemSettingsFollower {
    /// How long System Settings' window is waited for, once asked.
    static let patience = Duration.seconds(5)

    private let started: ContinuousClock.Instant
    private var last: NSRect?
    private var stoodBeside: NSRect?

    init(startedAt started: ContinuousClock.Instant) {
        self.started = started
    }

    var hasStoodBeside: Bool { stoodBeside != nil }

    /// Where to stand, once `frame` is the same two looks in a row and new, so the panel glides
    /// once at the end of a drag rather than lagging through it. Taken as stood beside.
    mutating func rest(_ frame: NSRect) -> (frame: NSRect, isFirst: Bool)? {
        defer { last = frame }
        guard frame == last, frame != stoodBeside else { return nil }
        defer { stoodBeside = frame }
        return (frame, isFirst: !hasStoodBeside)
    }

    /// Whether to wait while System Settings is not in front: as long as it runs once its window
    /// has been stood beside, and only for `patience` before it first comes.
    func waits(isRunning: Bool, at now: ContinuousClock.Instant) -> Bool {
        isRunning && (hasStoodBeside || now - started < Self.patience)
    }
}
