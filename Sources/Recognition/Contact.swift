import Foundation

/// One unbroken period of one touch being on the glass. A touch gone and down again inside the
/// dropout interval, or hidden while other fingers were down, is one contact. Only the engine
/// builds one.
public struct Contact: Sendable {
    public let touch: Touch
    public let trackpad: TrackpadNumber
    /// Where it landed, and what travel is measured from, across a dropout too.
    public let origin: Position
    public internal(set) var position: Position
    public let landed: Instant
    /// When it left, and nil while it is still down.
    public internal(set) var lifted: Instant?
    /// The furthest it has been from `origin`.
    public internal(set) var travel: Millimetres

    /// When this contact stops being able to tap: its group's first landing plus the duration cap.
    /// Set by `glass` as it publishes, and absent on a contact inside a settled `Tap`. An instant
    /// already behind it means a contact that can no longer fire, so a reader draws the light from
    /// how much of the window is left.
    public internal(set) var expires: Instant?

    /// Whether the trackpad is hiding this contact rather than the finger having left: it outlived
    /// the tap window, and a younger contact was on the glass when it was reported gone. False
    /// while it is down.
    var hidden: Bool = false
}

extension Contact {
    init(landing sample: Sample, at time: Instant) {
        self.init(
            touch: sample.touch, trackpad: sample.trackpad,
            origin: sample.position, position: sample.position,
            landed: time, lifted: nil, travel: 0, expires: nil
        )
    }

    func isOf(_ sample: Sample) -> Bool {
        touch == sample.touch && trackpad == sample.trackpad
    }
}
