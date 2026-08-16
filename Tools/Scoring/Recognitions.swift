import Recogniser

/// What a list of recognitions says, read the four ways anything here ever reads it.
public extension Recognition {
    var acceptance: CohortMetrics? {
        if case let .tapAccepted(metrics) = self { metrics } else { nil }
    }
}

/// Which of the three a recognition is.
///
/// A recognition carries no time, so order alone says which came first.
public enum RecognitionKind {
    case tap
    case refused
    case gesture
}

public extension [Recognition] {
    var kinds: [RecognitionKind] {
        map {
            switch $0 {
            case .tapAccepted: .tap
            case .tapRefused: .refused
            case .gesture: .gesture
            }
        }
    }

    var acceptances: [CohortMetrics] {
        compactMap(\.acceptance)
    }

    var refusals: [(metrics: CohortMetrics, reason: RefusalReason)] {
        compactMap { if case let .tapRefused(metrics, reason) = $0 { (metrics, reason) } else { nil } }
    }

    var gestures: [Gesture] {
        compactMap { if case let .gesture(gesture) = $0 { gesture } else { nil } }
    }
}
