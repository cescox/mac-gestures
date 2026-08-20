import Foundation
import Frames
import Recogniser

/// The live pairing of a `TrackpadSensor`'s stream and the recognition engine. Every listener hears
/// a frame before the engine acts on it, whatever order they subscribed in. Deadlines are in the
/// stream's timebase: an uptime or wall clock stops waking after a sleep. Never holds a sensor:
/// `ingest` and `notice` match its closures, keeping AppKit out of this module.
@MainActor
public final class TrackpadMonitor {
    public struct Token: Hashable, Sendable {
        fileprivate let value: Int
    }

    private struct Listener {
        var frame: (Frame) -> Void = { _ in }
        var notice: (Notice) -> Void = { _ in }
        var recognition: (Recognition) -> Void = { _ in }
    }

    private var permanentListeners: [Listener] = []
    private var temporaryListeners: [Token: Listener] = [:]
    private var nextToken = 0

    private var recogniser = Recogniser()
    private let alarm: Alarm

    public init(alarm: Alarm) {
        self.alarm = alarm
    }

    public func permanent(
        frame: @escaping (Frame) -> Void = { _ in },
        notice: @escaping (Notice) -> Void = { _ in },
        recognition: @escaping (Recognition) -> Void = { _ in }
    ) {
        permanentListeners.append(Listener(frame: frame, notice: notice, recognition: recognition))
    }

    @discardableResult
    public func subscribe(
        frame: @escaping (Frame) -> Void = { _ in },
        notice: @escaping (Notice) -> Void = { _ in },
        recognition: @escaping (Recognition) -> Void = { _ in }
    ) -> Token {
        nextToken += 1
        let token = Token(value: nextToken)
        temporaryListeners[token] = Listener(frame: frame, notice: notice, recognition: recognition)
        return token
    }

    /// Safe to call twice, or with a token already dropped.
    public func unsubscribe(_ token: Token) {
        temporaryListeners.removeValue(forKey: token)
    }

    /// Matches `TrackpadSensor`'s `report` closure, so a caller wires them directly. Every listener
    /// first, the engine second: the order is not negotiable.
    public func ingest(_ frame: Frame) {
        tellEveryListener { $0.frame(frame) }
        deliver(recogniser.ingest(frame), at: frame.time)
    }

    /// Matches `TrackpadSensor`'s `notice` closure, so a caller wires them directly.
    /// `.trackpadsForgotten` is the one the engine acts on: its state is keyed on dropped numbers.
    /// It stops the alarm rather than re-winding it: there is no instant to measure a delay from.
    public func notice(_ notice: Notice) {
        tellEveryListener { $0.notice(notice) }
        guard case .trackpadsForgotten = notice else { return }
        recogniser.forgetTrackpads()
        alarm.cancel()
    }

    /// Reports what fell due at the instant the recogniser asked to be woken at: the deadline
    /// itself, handed back by the alarm.
    private func woke(at time: TimeInterval) {
        deliver(recogniser.wake(at: time), at: time)
    }

    /// Winds the alarm before telling listeners: a report runs whatever the app hangs off it, and
    /// the deadline is not that code's to delay.
    private func deliver(
        _ answered: (recognitions: [Recognition], nextWake: TimeInterval?),
        at time: TimeInterval
    ) {
        if let deadline = answered.nextWake {
            // A deadline already past is not a mistake: a frame reaches only its own trackpad, so
            // another trackpad's wake may still be owed. A delay of nothing rings at once.
            alarm.ring(in: max(0, deadline - time)) { [weak self] in self?.woke(at: deadline) }
        } else {
            alarm.cancel()
        }

        for recognition in answered.recognitions {
            tellEveryListener { $0.recognition(recognition) }
        }
    }

    /// The one place every listener is reached, so none sees a different set.
    private func tellEveryListener(_ tell: (Listener) -> Void) {
        for listener in permanentListeners { tell(listener) }
        for listener in temporaryListeners.values { tell(listener) }
    }
}
