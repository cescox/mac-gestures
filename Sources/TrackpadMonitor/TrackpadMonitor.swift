import Foundation
import Frames
import Recogniser

/// The live pairing of a `TrackpadSensor`'s stream and the recognition engine. Every listener hears
/// a frame before the engine acts on it, by structure rather than by order. Deadlines are in the
/// stream's timebase: an uptime or wall clock stops waking after a sleep. Never holds a sensor:
/// `ingest` and `notice` match its closures, keeping AppKit out of this module.
@MainActor
public final class TrackpadMonitor {
    /// Cannot be made outside this file, so only whoever kept a token can drop its listener.
    public struct Token: Equatable, Sendable {
        fileprivate let value: Int
    }

    private struct Listener {
        let token: Token
        let frame: (Frame) -> Void
        let notice: (Notice) -> Void
        let recognition: (Recognition) -> Void
    }

    /// Every listener, in subscribe order. An array, because a dictionary iterates differently
    /// between processes and two listeners on one frame would swap places between runs.
    private var listeners: [Listener] = []
    private var nextToken = 0

    private var recogniser = Recogniser()
    private let alarm: Alarm

    /// The contacts still able to be one tap, each with when its window closes, in the caller's
    /// clock. Read at draw time rather than pushed, so a page attaching mid-stream sees the current
    /// value.
    public private(set) var candidates: [ContactNumber: Date] = [:]

    public init(alarm: Alarm) {
        self.alarm = alarm
    }

    /// The result is deliberately not discardable: a subscriber that means to go away has to keep
    /// its token.
    public func subscribe(
        frame: @escaping (Frame) -> Void = { _ in },
        notice: @escaping (Notice) -> Void = { _ in },
        recognition: @escaping (Recognition) -> Void = { _ in }
    ) -> Token {
        nextToken += 1
        let token = Token(value: nextToken)
        listeners.append(
            Listener(token: token, frame: frame, notice: notice, recognition: recognition)
        )
        return token
    }

    /// Safe to call twice, or with a token already dropped.
    public func unsubscribe(_ token: Token) {
        listeners.removeAll { $0.token == token }
    }

    /// Matches `TrackpadSensor`'s `report` closure, so a caller wires them directly. Every listener
    /// first, the engine second: the order is not negotiable.
    public func ingest(_ frame: Frame) {
        tellEveryListener { $0.frame(frame) }
        deliver(recogniser.ingest(frame), at: frame.time)
    }

    /// Matches `TrackpadSensor`'s `notice` closure, so a caller wires them directly. Both kinds of
    /// dropped number are acted on, since the engine is keyed on trackpads and contacts. It stops
    /// the alarm rather than re-winding it: there is no instant to measure a delay from.
    public func notice(_ notice: Notice) {
        tellEveryListener { $0.notice(notice) }
        switch notice {
        case .tapReenabled, .trackpadsForgotten:
            // Every trackpad, even for a notice that dropped only contacts: a gesture left counting
            // across the dead window is better dropped than completed. Forgetting answers nothing,
            // so the candidates are cleared by hand.
            recogniser.forgetTrackpads()
            candidates = [:]
            alarm.cancel()
        case .departuresUnwatched:
            break
        }
    }

    /// Reports what fell due at the instant the recogniser asked to be woken at: the deadline
    /// itself, handed back by the alarm.
    private func woke(at time: TimeInterval) {
        deliver(recogniser.wake(at: time), at: time)
    }

    /// Winds the alarm before telling listeners: a report runs whatever the app hangs off it, and
    /// the deadline is not that code's to delay.
    private func deliver(
        _ answered: (recognitions: [Recognition], candidates: [ContactNumber: TimeInterval], nextWake: TimeInterval?),
        at time: TimeInterval
    ) {
        // Every recognition arrives through here, so candidacy cannot change anywhere unseen. Each
        // close crosses into the caller's clock by a subtraction inside the stream's timebase.
        candidates = answered.candidates.mapValues { Date(timeIntervalSinceNow: $0 - time) }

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

    /// The one place every listener is reached, so none sees a different set or order.
    private func tellEveryListener(_ tell: (Listener) -> Void) {
        for listener in listeners { tell(listener) }
    }
}
