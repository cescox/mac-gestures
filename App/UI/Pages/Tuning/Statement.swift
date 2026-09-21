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
        /// The app is off, or on but its tap has not started: `Listening.isListening` cannot tell
        /// them apart. Not a missing permission: the banner above the page says that.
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

    var words: String {
        switch reading {
        case let .counting(gesture), let .fired(gesture):
            Self.joined(Fingers.label(gesture.fingers), gesture.label)
        case .invitation:
            String(
                localized: "Tap or swipe to try it out",
                comment: """
                    Tuning's readout before anything has been tried on the trackpad, inviting the \
                    first try. Names both kinds of gesture, since either is read here.
                    """
            )
        case let .travelled(distance):
            Self.sentence(for: distance)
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

    private static func joined(_ fingers: String, _ did: String) -> String {
        String(
            localized: "\(fingers) · \(did)",
            comment: """
                Two halves of a gesture joined on one line, as "3 Fingers · 2 Taps" or "3 Fingers \
                · Swipe Left" on Tuning's readout. Both values arrive already worded, so only \
                the separator is yours. The key is the format itself, so anything else joining \
                two values this way shares it.
                """
        )
    }

    /// The engine reports this only where travel is the whole reason.
    private static func sentence(for distance: Millimetres) -> String {
        String(
            localized: "Your fingers moved \(Int(distance.value.rounded())) mm — too far for a tap",
            comment: """
                Tuning's readout when a tap was refused for moving too far, with how far the \
                fingers actually went in millimetres — for example "Your fingers moved 18 mm — \
                too far for a tap". Finger drift's caption echoes this wording.
                """
        )
    }
}
