import Foundation
import Recogniser

/// The live alarm: one `Timer` on the main run loop, replaced whenever the deadline moves.
@MainActor
final class TimerAlarm: Alarm {
    // `nonisolated(unsafe)` because `deinit` is not isolated; touched only in `ring`, `cancel` and
    // `deinit`.
    private nonisolated(unsafe) var timer: Timer?
    private var fire: (() -> Void)?

    /// The run loop holds the timer whether or not anything holds this; invalidating takes it off.
    deinit {
        timer?.invalidate()
    }

    func ring(in delay: TimeInterval, _ fire: @escaping () -> Void) {
        cancel()
        self.fire = fire

        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            // Added to the main run loop below, so this block is already on the main thread.
            MainActor.assumeIsolated { self?.fire?() }
        }
        // Common modes, like the event tap's source: frames arrive while a menu is open, and a wake
        // in the default mode alone would not.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        fire = nil
    }
}
