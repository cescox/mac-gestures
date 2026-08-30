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

/// One `Timer` on the main run loop, in common modes so an open menu does not stop it firing.
/// A timer left scheduled when another replaces it fires twice; a cancel must invalidate it.
/// Each caller holds its own clock, so a cancel on one never stops another's.
@MainActor
public final class Clock: Scheduling {
    // `nonisolated(unsafe)` because `deinit` is not isolated and must invalidate it.
    private nonisolated(unsafe) var timer: Timer?
    /// Held here, not captured by the timer's `@Sendable` block, so it stays on this actor.
    private var fire: (() -> Void)?

    public init() {}

    /// The run loop holds the timer whether or not anything holds this; invalidating takes it off.
    deinit {
        timer?.invalidate()
    }

    /// Runs `fire` inside the timer's callback, never a later turn: a tap is published at one of
    /// these deadlines, and a turn's delay shows on the pad.
    public func schedule(
        in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void
    ) {
        cancel()
        self.fire = fire

        let timer = Timer(timeInterval: seconds, repeats: repeats) { [weak self] _ in
            // Added to the main run loop below, so this block is already on the main thread.
            MainActor.assumeIsolated { self?.fire?() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func cancel() {
        timer?.invalidate()
        timer = nil
        fire = nil
    }
}
