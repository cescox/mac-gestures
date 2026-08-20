import Recogniser

/// What a list of recognitions says, read the four ways anything here ever reads it.
public extension Recognition {
    var acceptance: CohortMetrics? {
        if case let .tapAccepted(metrics, _) = outcome { metrics } else { nil }
    }
}

/// Which of the three a recognition is, with nothing else about it.
public enum RecognitionKind {
    case tap
    case refused
    case gesture
}

public extension [Recognition] {
    var kinds: [RecognitionKind] {
        map {
            switch $0.outcome {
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
        compactMap { if case let .tapRefused(metrics, reason) = $0.outcome { (metrics, reason) } else { nil } }
    }

    var gestures: [Gesture] {
        compactMap { if case let .gesture(gesture) = $0.outcome { gesture } else { nil } }
    }
}
