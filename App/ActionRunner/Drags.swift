import Foundation
import Recognition

/// The drags under way: each holds a button down through a gesture that lasts and moves the
/// pointer with the hand, at the Tracking speed set as it began.
@MainActor
struct Drags {
    private let posting: Posting
    private let trackingSpeed: @MainActor () -> Double

    /// By stroke, released at the end without asking the bindings, which may have changed since.
    private var underWay: [Stroke.ID: Drag] = [:]

    /// Each trackpad's frame, as its reports during drags show it.
    private var frames: [TrackpadNumber: Frame] = [:]

    init(posting: Posting, trackingSpeed: @escaping @MainActor () -> Double) {
        self.posting = posting
        self.trackingSpeed = trackingSpeed
    }

    /// Presses `button`, then moves the pointer by the slide made before the hand crossed the
    /// drift, spread over the frames it took, so the drag does not start with a jump.
    mutating func begin(
        _ hand: Stroke, holding button: KeyOrButton, slide: Slide, at instant: Instant
    ) {
        let drag = Drag(
            button: button, trackpad: hand.trackpad,
            acceleration: PointerAcceleration(trackingSpeed: trackingSpeed()), lastReport: instant)
        underWay[hand.id] = drag
        let frame = frames[hand.trackpad, default: Frame()].seconds
        let made = max(1, Int(((instant - slide.since) / frame).rounded()))
        posting.press(button)
        let before = drag.acceleration.points(for: slide.displacement, frame: frame, frames: made)
        posting.drag(button, by: before)
    }

    mutating func move(_ id: Stroke.ID, by step: Displacement, at instant: Instant) {
        guard var drag = underWay[id] else { return }
        frames[drag.trackpad, default: Frame()].heard(instant - drag.lastReport)
        drag.lastReport = instant
        underWay[id] = drag
        let frame = frames[drag.trackpad, default: Frame()].seconds
        posting.drag(drag.button, by: drag.acceleration.points(for: step, frame: frame))
    }

    mutating func end(_ id: Stroke.ID) {
        guard let drag = underWay.removeValue(forKey: id) else { return }
        posting.release(drag.button)
    }

    private struct Drag {
        let button: KeyOrButton
        let trackpad: TrackpadNumber
        let acceleration: PointerAcceleration
        var lastReport: Instant
    }

    /// A trackpad's touch frame: the median of the recent intervals between its reports, which
    /// jitter one by one. The Magic Trackpad's frame until enough are heard to judge.
    private struct Frame {
        private var intervals: [TimeInterval] = []

        var seconds: TimeInterval {
            guard intervals.count >= Self.enough else { return Self.magicTrackpad }
            let sorted = intervals.sorted()
            return sorted[sorted.count / 2]
        }

        /// A longer interval is the hand resting, not a frame.
        mutating func heard(_ interval: TimeInterval) {
            guard interval > 0, interval < Self.longest else { return }
            intervals = (intervals + [interval]).suffix(Self.kept)
        }

        private static let magicTrackpad = 0.015
        private static let longest = 0.05
        private static let enough = 5
        private static let kept = 15
    }
}
