import Foundation
import Recognition

/// What the line says at one instant. `said` is its identity: an identical statement twice is two
/// events and fades twice.
struct Statement {
    let said: Date
    /// When it last had something to report. Not `said`: a second tap develops the statement in
    /// place, so continuous tapping never looks idle.
    let heard: Date
    let reading: Reading

    /// `disabled` is the app's own; the rest come from the engine.
    enum Reading {
        case invitation
        /// Off, not yet tapping, or not allowed: `Listening.isListening` cannot tell them apart.
        case disabled
        case counting(Gesture)
        case fired(Gesture)
        case travelled(Millimetres)

        /// Dimmed, iconless and never expired by the idle timeout. A refusal is not standing.
        var isStanding: Bool {
            switch self {
            case .invitation, .disabled: true
            case .counting, .fired, .travelled: false
            }
        }

        var isFired: Bool {
            if case .fired = self { true } else { false }
        }
    }

    static var invitation: Statement {
        let now = Date()
        return Statement(said: now, heard: now, reading: .invitation)
    }

    /// The most recent event wins: a refusal or swipe while a gesture counts is shown, and the
    /// countdown does not come back.
    /// `pending` is the gesture the engine is counting now.
    func after(_ outcome: Outcome, pending: Gesture?, at now: Date) -> Statement {
        switch outcome {
        case .accepted:
            // Nothing counting: hold the last true thing.
            guard let pending else { return self }
            if case let .counting(standing) = reading, standing.fingers == pending.fingers {
                return Statement(said: said, heard: now, reading: .counting(pending))
            }
            return Statement(said: now, heard: now, reading: .counting(pending))

        case let .refused(stroke, _):
            return Statement(said: now, heard: now, reading: .travelled(stroke.travel))

        case let .fired(gesture, _):
            if case let .counting(standing) = reading, standing == gesture {
                return Statement(said: said, heard: now, reading: .fired(gesture))
            }
            return Statement(said: now, heard: now, reading: .fired(gesture))
        }
    }

    /// The sentence for a reading; a reading with none stops this compiling rather than showing a
    /// blank line.
    var sentence: String {
        switch reading {
        case let .counting(gesture), let .fired(gesture):
            gesture.name
        case .invitation:
            String(
                localized: "Tap or swipe to try it out",
                comment: """
                    Tuning's readout before anything has been tried on the trackpad, inviting the \
                    first try. Names both kinds of gesture, since either is read here.
                    """
            )
        case let .travelled(distance):
            Self.refusal(travelling: distance)
        case .disabled:
            String(
                localized: "\(Bundle.main.name) isn't listening right now",
                comment: """
                    Tuning's readout while the app is switched off, or on but not yet reading \
                    the trackpad — the same line either way, since this page cannot tell the two \
                    apart. %@ is the app's name.
                    """
            )
        }
    }

    /// The engine reports this only where travel is the whole reason.
    private static func refusal(travelling distance: Millimetres) -> String {
        String(
            localized: "Your fingers moved \(Int(distance.value.rounded())) mm — too far for a tap",
            comment: """
                Tuning's readout when a tap was refused for moving too far, with how far the \
                fingers actually went in millimetres — for example "Your fingers moved 18 mm — \
                too far for a tap". The limit they went past is Finger drift, the slider behind \
                Advanced.
                """
        )
    }
}
