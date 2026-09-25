import Foundation

/// A clock, taken in place of a `Timer` so a test can fire it by hand.
///
/// The work is synchronous: a deadline can be the instant a tap is published, so deferring it to
/// a later turn is latency a person sees.
@MainActor
public protocol Scheduling {
    /// Calls `fire` after `seconds`, and every `seconds` after that while `repeats`, in place of
    /// whatever this clock had scheduled before. Never a negative interval.
    func schedule(in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void)
    /// Drops whatever is scheduled.
    func cancel()
}
