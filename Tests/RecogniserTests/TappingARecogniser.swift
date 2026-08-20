import Authoring
import Foundation

@testable import Recogniser

/// Tapping straight onto a recogniser; here rather than in the shared kit, because both overloads
/// name a type only this suite can see.
extension Tapping {
    @discardableResult
    mutating func tap(
        _ fingers: Int,
        at time: TimeInterval,
        on recogniser: inout TrackpadRecogniser
    ) -> (recognitions: [Recognition], nextWake: TimeInterval?) {
        let tapped = tap(fingers, at: time)
        _ = recogniser.ingest(tapped.landing)
        return recogniser.ingest(tapped.lifting)
    }

    @discardableResult
    mutating func tap(
        _ fingers: Int,
        on trackpad: Int = 1,
        at time: TimeInterval,
        through recogniser: inout Recogniser
    ) -> (recognitions: [Recognition], nextWake: TimeInterval?) {
        let tapped = tap(fingers, at: time, on: trackpad)
        _ = recogniser.ingest(tapped.landing)
        return recogniser.ingest(tapped.lifting)
    }
}
