import Foundation

/// One visit to the glass by one touch, with the dropouts and hides of its touch healed. One value
/// for the engine's record and what it publishes; the flags it keeps beside the readings are not
/// public.
public struct Contact: Sendable {
    public let touch: Touch
    public let trackpad: TrackpadNumber
    public let size: Size
    /// Where it landed, and what travel is measured from, across a dropout too. Also what the palm
    /// guard judges: where a contact is now never changes whether it is guarded.
    public internal(set) var origin: Position
    public internal(set) var position: Position
    /// When it landed. Only the engine moves it, and only to `landedAgain`.
    public internal(set) var landed: Instant
    /// When it left, and nil while it is still down.
    public internal(set) var lifted: Instant?
    /// The furthest it has been from `origin`.
    public internal(set) var travel: Millimetres

    /// Whether the trackpad is hiding this contact rather than the finger having left: it could
    /// never tap, and a younger contact was on the glass when it was reported gone. The trackpad
    /// hides a resting touch while other fingers are down, and reports it again as a landing when
    /// they lift. False while it is down.
    var hidden: Bool = false

    /// Whether the stroke this contact was in has swiped the drift. Kept here rather than on the
    /// stroke, which is derived again on every read: a published swipe cannot be recomputed away.
    var swiped: Bool = false

    /// Whether this contact was of the hand that made a click, which its stroke can never also be a
    /// tap for. Kept here for the reason `swiped` is.
    var clicked: Bool = false

    /// When its touch last came back after the trackpad let it go on a clear pad, once its stroke's
    /// window had closed. Provisional: a touch that stays gone a dropout interval with a tap is
    /// read back as a landing. A hidden contact's return is never in question.
    var landedAgain: Instant?

    /// A contact as a caller states it, for a fixture written as a literal. Nothing checks the
    /// fields against each other: the author states a reading rather than making one.
    public init(
        touch: Touch, trackpad: TrackpadNumber, size: Size, origin: Position, position: Position,
        landed: Instant, lifted: Instant?, travel: Millimetres
    ) {
        self.touch = touch
        self.trackpad = trackpad
        self.size = size
        self.origin = origin
        self.position = position
        self.landed = landed
        self.lifted = lifted
        self.travel = travel
    }
}

extension Contact {
    init(landing sample: Sample, at time: Instant) {
        self.init(
            touch: sample.touch, trackpad: sample.trackpad, size: sample.size,
            origin: sample.position, position: sample.position,
            landed: time, lifted: nil, travel: 0
        )
    }

    func isOf(_ sample: Sample) -> Bool {
        touch == sample.touch && trackpad == sample.trackpad
    }

    /// Whether this is that contact, wherever each copy was read: one touch's contacts land in
    /// order and never overlap, so the touch and its landing name exactly one. Keyed on `landed`,
    /// which reading a contact back moves, so the glass regroups after it.
    func isSame(as other: Contact) -> Bool {
        touch == other.touch && trackpad == other.trackpad && landed == other.landed
    }
}
