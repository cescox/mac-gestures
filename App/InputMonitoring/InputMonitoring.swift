import Clocks
import CoreGraphics
import Foundation
import Observation

/// The permission a listen-only event tap needs. macOS answers a process once and repeats it for as
/// long as it lives, so the launch read is handed in and every later read goes to `ask`, a child
/// process of the app. Once granted, a process keeps seeing taps until it quits: `isHeld` stays
/// true while `isGranted` follows System Settings.
@MainActor
@Observable
final class InputMonitoring {
    /// What System Settings says now, as last asked.
    private(set) var isGranted: Bool
    /// True from the first yes until the process quits, whatever System Settings has said since.
    private(set) var isHeld: Bool

    /// macOS's answer, taken directly: honest only in a process that has never asked.
    nonisolated static func askTheSystem() -> Bool { CGPreflightListenEventAccess() }

    /// How often a refusal is asked about again. Asked only while not held: once held, nothing a
    /// clock could catch changes anything for this process.
    private static let asksEvery: TimeInterval = 3

    private let ask: () async -> Bool?
    private let clock: Scheduling
    private let granted: () -> Void

    /// Takes the launch answer and watches nothing: `askAgain()` is the caller's to start. `ask` is
    /// the seam, answering `nil` when it could not ask at all. `granted` is called once, when the
    /// permission becomes held.
    init(
        isGranted: Bool,
        ask: @escaping () async -> Bool?,
        clock: Scheduling,
        granted: @escaping () -> Void
    ) {
        self.isGranted = isGranted
        self.isHeld = isGranted
        self.ask = ask
        self.clock = clock
        self.granted = granted
    }

    /// Asks again, whenever a person could be seeing the answer and whenever the clock comes round.
    /// Announces the grant once. An ask that could not be made leaves everything as it was, clock
    /// included.
    func askAgain() async {
        guard let answer = await ask() else { return }
        if answer != isGranted { isGranted = answer }

        guard !isHeld else { return }
        // Re-armed on every ask: `every` replaces whatever clock was running.
        if answer {
            isHeld = true
            clock.cancel()
            granted()
        } else {
            // The task is started here, not in the clock: a clock runs its work in the timer's own
            // callback.
            clock.schedule(in: Self.asksEvery, repeats: true) { [weak self] in
                Task { await self?.askAgain() }
            }
        }
    }
}
