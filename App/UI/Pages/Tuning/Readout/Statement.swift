import Foundation
import Recognition

/// What the line says at one instant. `said` is its identity: an identical statement twice is
/// two events and fades twice.
struct Statement {
    let said: Date
    /// When it last had something to report. Not `said`: a second tap develops the statement in
    /// place, so continuous tapping never looks idle.
    let heard: Date
    let kind: Kind

    /// `disabled` is the app's own; the rest come from the engine.
    enum Kind {
        case invitation
        /// Not reading the trackpad, and why, as the person is told it.
        case disabled(String)
        case counting(Gesture)
        case fired(Gesture)
        case strayed(Millimetres)

        /// Dimmed, iconless and never expired by the idle timeout. A refusal is not standing.
        var isStanding: Bool {
            switch self {
            case .invitation, .disabled: true
            case .counting, .fired, .strayed: false
            }
        }

        var isFired: Bool {
            if case .fired = self { true } else { false }
        }
    }

    /// Disabled already if not listening, so a launch never flashes the invitation. Said at the
    /// distant past so it stays one statement. `unavailable` is why the app is not reading, nil
    /// while it is.
    static func opening(unavailable: String?) -> Statement {
        Statement(said: .distantPast, heard: .distantPast, kind: kind(unavailable: unavailable))
    }

    /// Disabled overrides whatever stood, since nothing would replace a stale statement.
    func afterSwitching(unavailable: String?, at now: Date) -> Statement {
        Statement(said: now, heard: now, kind: Self.kind(unavailable: unavailable))
    }

    private static func kind(unavailable: String?) -> Kind {
        unavailable.map(Kind.disabled) ?? .invitation
    }

    func afterSilence(isListening: Bool, at now: Date) -> Statement {
        guard !kind.isStanding, isListening else { return self }
        return Statement(said: now, heard: now, kind: .invitation)
    }

    /// A gesture that fired stays against a tap arriving with it: naming the new count would hide
    /// the gesture whose action just ran. Otherwise the latest event wins.
    func after(_ events: [GestureEvent], pending: Gesture?, at now: Date) -> Statement {
        var statement = self
        var aGestureFired = false
        for event in events {
            switch event {
            case .tapped where aGestureFired:
                continue
            case .tapped:
                statement = statement.afterATap(pending: pending, at: now)
            case let .strayed(stroke, _):
                statement = Statement(said: now, heard: now, kind: .strayed(stroke.travel))
            case let .fired(gesture, _):
                statement = statement.afterFiring(gesture, at: now)
                aGestureFired = true
            case .clicked:
                // Only the fingers that clicked: the `fired` right behind it names the click.
                continue
            case .began, .moved, .ended:
                // `GestureHistory` keeps none of a gesture that lasts.
                continue
            }
        }
        return statement
    }

    private func afterATap(pending: Gesture?, at now: Date) -> Statement {
        // Nothing counting: hold the last true thing.
        guard let pending else { return self }
        if case let .counting(standing) = kind, standing.fingers == pending.fingers {
            return Statement(said: said, heard: now, kind: .counting(pending))
        }
        return Statement(said: now, heard: now, kind: .counting(pending))
    }

    private func afterFiring(_ gesture: Gesture, at now: Date) -> Statement {
        if case let .counting(standing) = kind, standing == gesture {
            return Statement(said: said, heard: now, kind: .fired(gesture))
        }
        return Statement(said: now, heard: now, kind: .fired(gesture))
    }

    var sentence: String {
        switch kind {
        case let .counting(gesture), let .fired(gesture):
            gesture.name
        case .invitation:
            String(
                localized: "Tap, swipe or click to try it out",
                comment: """
                    Tuning's readout before anything has been tried on the trackpad, inviting the \
                    first try. Names all three kinds of gesture, since any of them is read here.
                    """
            )
        case let .strayed(distance):
            Self.refusal(travelling: distance)
        case let .disabled(why):
            why
        }
    }

    /// The engine reports this only where travel is the whole reason.
    private static func refusal(travelling distance: Millimetres) -> String {
        String(
            localized: "A finger moved \(Int(distance.value.rounded())) mm — too far for a tap",
            comment: """
                Tuning's readout when a tap was refused because one finger moved too far while the \
                hand stayed put (a hand moving together is a swipe), with how far that finger \
                went in millimetres — for example "A finger moved 18 mm — too far for a tap". \
                The limit it went past is Finger drift, the slider behind Advanced.
                """
        )
    }
}
