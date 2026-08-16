import Foundation
import Recogniser

/// The finger counts this product offers: one and two belong to the system, and nothing offers more
/// than five, so counting a larger cohort would report a false fire the product could not make.
public let offeredFingerCounts = 3...5

/// A finger count and a reason, which is how refusals are counted.
public struct Refusal: Hashable {
    public let fingers: Int
    public let reason: RefusalReason

    public init(fingers: Int, reason: RefusalReason) {
        self.fingers = fingers
        self.reason = reason
    }
}

/// A gesture and how many times it fired in a row; anything that interrupted it shows as a break.
///
/// Not `Run`, which is a recording of one gesture performed a stated number of times.
public struct Streak: Equatable {
    public let gesture: Gesture
    public let times: Int

    public init(_ fingers: Int, taps: Int, times: Int) {
        gesture = Gesture(fingers: fingers, taps: taps)
        self.times = times
    }
}

/// A scoreboard for a replay.
///
/// Keeps what the recogniser said and when, and counts nothing until asked; every view derives from
/// that one list. It makes no judgement: the denominator for recall is the human's count.
public struct Tally {
    /// Every recognition, in order, at the replay clock's instant: for an accepted tap, the last
    /// lift.
    public private(set) var recognitions: [(at: TimeInterval, recognition: Recognition)] = []

    public init() {}

    public mutating func absorb(_ recognitions: [Recognition], at time: TimeInterval) {
        self.recognitions.append(contentsOf: recognitions.map { (time, $0) })
    }

    public var gestures: [Gesture] { recognitions.map(\.recognition).gestures }

    public var accepted: [(at: TimeInterval, metrics: CohortMetrics)] {
        recognitions.compactMap { entry in
            entry.recognition.acceptance.map { (entry.at, $0) }
        }
    }

    public var refusals: [Refusal: Int] {
        recognitions.map(\.recognition).refusals.reduce(into: [:]) { counts, refusal in
            counts[Refusal(fingers: refusal.metrics.fingers, reason: refusal.reason), default: 0] += 1
        }
    }

    public var streaks: [Streak] {
        gestures.reduce(into: []) { streaks, gesture in
            if let last = streaks.last, last.gesture == gesture {
                streaks[streaks.count - 1] = Streak(gesture.fingers, taps: gesture.taps, times: last.times + 1)
            } else {
                streaks.append(Streak(gesture.fingers, taps: gesture.taps, times: 1))
            }
        }
    }

    /// Gestures at a finger count the product offers: the ones that could have fired an action.
    public var offeredGestures: [Gesture] {
        gestures.filter { offeredFingerCounts.contains($0.fingers) }
    }

    public var offeredTaps: [(at: TimeInterval, metrics: CohortMetrics)] {
        accepted.filter { offeredFingerCounts.contains($0.metrics.fingers) }
    }

    /// The refusals that stood between the recordings and a false fire.
    public var offeredRefusals: Int {
        refusals.filter { offeredFingerCounts.contains($0.key.fingers) }.values.reduce(0, +)
    }
}
