import Foundation

/// Goes off once, later. The seam that lets a test ring it itself instead of waiting.
@MainActor
public protocol Alarm {
    /// Goes off after `delay`, in place of any ring not yet made. Never a negative delay.
    func ring(in delay: TimeInterval, _ fire: @escaping () -> Void)
    /// Drops a ring not yet made.
    func cancel()
}
