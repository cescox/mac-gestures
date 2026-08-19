import Foundation
import Frames

/// Goes off once, later. The seam that lets `Waking` be tested without a run loop.
@MainActor
public protocol Alarm {
    /// Goes off after `delay`, in place of any ring not yet made. Never a negative delay.
    func ring(in delay: TimeInterval, _ fire: @escaping () -> Void)
    /// Drops a ring not yet made.
    func cancel()
}

/// Keeps the recogniser woken: hands it the frames, and comes back at the instant it asks for,
/// re-reading the deadline after every mutating call. No clock of its own: a delay is the deadline
/// less the instant just given, in the event stream's timebase.
@MainActor
public final class Waking {
    private var recogniser = Recogniser()
    private let alarm: Alarm
    private let report: (Recognition, TimeInterval) -> Void

    /// `report` is told each recognition with the instant it happened at.
    public init(alarm: Alarm, report: @escaping (Recognition, TimeInterval) -> Void) {
        self.alarm = alarm
        self.report = report
    }

    /// Reads one frame, and reports whatever it completed.
    public func ingest(_ frame: Frame) {
        settle(recogniser.ingest(frame), at: frame.time)
    }

    /// Drops every trackpad, and the wake that was owed for one. For a trackpad departure, or a
    /// caller that has stopped listening and may not have a gesture fire after it. It stops the
    /// alarm rather than resetting it: nothing is owed afterwards, and there is no instant to
    /// measure from.
    public func forgetTrackpads() {
        recogniser.forgetTrackpads()
        alarm.cancel()
    }

    /// Reports what fell due at the instant the recogniser asked to be woken at: the deadline
    /// itself, handed back by the alarm.
    private func woke(at time: TimeInterval) {
        settle(recogniser.wake(at: time), at: time)
    }

    /// The one place `nextWake` is read, on the way out of every call that can move it. Wound
    /// before anything is reported, so the app's handling cannot delay the deadline.
    private func settle(_ recognitions: [Recognition], at time: TimeInterval) {
        if let deadline = recogniser.nextWake {
            // A deadline already past is not a mistake: a frame reaches only its own trackpad, so
            // another trackpad's wake may still be owed. A delay of nothing rings at once.
            alarm.ring(in: max(0, deadline - time)) { [weak self] in self?.woke(at: deadline) }
        } else {
            alarm.cancel()
        }

        for recognition in recognitions { report(recognition, time) }
    }
}
