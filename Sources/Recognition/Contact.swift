import Foundation

/// One unbroken period of one touch being on the glass. A touch gone and down again inside the
/// dropout interval, or hidden while other fingers were down, is one contact. Only the engine
/// builds one.
public struct Contact: Sendable {
    public let touch: Touch
    public let trackpad: TrackpadNumber
    let size: Size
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

    /// When this contact stops being able to tap: its group's first landing plus the duration cap.
    /// Set by `glass` as it publishes, and absent on a contact inside a settled `Tap`. An instant
    /// already behind it means a contact that can no longer fire, so a reader draws the light from
    /// how much of the window is left. A guarded contact never had a window and reads as unlit.
    public internal(set) var expires: Instant?

    /// Whether the trackpad is hiding this contact rather than the finger having left: it outlived
    /// the tap window, and a younger contact was on the glass when it was reported gone. False
    /// while it is down.
    var hidden: Bool = false

    /// When its touch last came back after the trackpad let it go on a clear pad, once it had
    /// outlived the tap window. A resting touch given back and a landed finger read the same until
    /// the touch stays gone a dropout interval; if it left with a tap, the contact is then read
    /// back as a landing.
    var landedAgain: Instant?
}

extension Contact {
    init(landing sample: Sample, at time: Instant) {
        self.init(
            touch: sample.touch, trackpad: sample.trackpad, size: sample.size,
            origin: sample.position, position: sample.position,
            landed: time, lifted: nil, travel: 0, expires: nil
        )
    }

    func isOf(_ sample: Sample) -> Bool {
        touch == sample.touch && trackpad == sample.trackpad
    }
}
