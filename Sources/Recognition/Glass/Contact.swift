import Foundation

/// One finger on the glass from landing to lifting, carried through dropouts and hiding.
public struct Contact: Identifiable, Sendable {
    /// One visit of a finger to the glass, never reused.
    public typealias ID = Int
    public internal(set) var id: ID

    /// The stream's touch, numbered; zero on a literal fixture.
    var touch = 0
    public let trackpad: TrackpadNumber
    public let size: Size
    /// Where it landed, or where its touch came back after it outlived its tap window. Kept
    /// across a dropout; what the palm guard judges.
    public internal(set) var origin: Position
    public internal(set) var position: Position
    /// Moved only when a provisional return is read back as a visit of its own, under a new id.
    public internal(set) var landed: Instant
    /// Nil while the engine believes it is on the glass, hidden by a landing included.
    public var lifted: Instant? {
        if case .hidden(_, .byALanding) = state { return nil }
        return ended
    }
    /// The furthest it has been from `origin`.
    public internal(set) var travel: Millimetres

    var state: State

    enum State: Equatable {
        case down
        /// macOS reports one finger of a held press at a time; the one left out is still down,
        /// until the press's last reported finger lifts or the button comes up.
        case leftOut(since: Instant)
        /// The trackpad stops reporting a resting touch while other fingers are down, and
        /// reports it again after.
        case hidden(since: Instant, Hiding)
        case lifted(at: Instant)
    }

    enum Hiding: Equatable {
        /// It ended in the report a finger landed in beside it: the trackpad's signature for a
        /// resting touch it stops reporting.
        case byALanding(uncovered: Uncovered?)
        /// A dropped resting touch or a lift, which nothing tells apart until the younger
        /// fingers lift.
        case unexplained
    }

    /// When the stream last reported it gone, lifted or hidden.
    var ended: Instant? {
        switch state {
        case .down, .leftOut: nil
        case let .hidden(since, _), let .lifted(since): since
        }
    }

    /// Its touch back after it outlived its tap window: a resting touch or a new landing, which
    /// look alike. If it leaves with a tap and stays gone, it is read back as a visit landed here.
    var landedAgain: Return?

    struct Return {
        let at: Instant
        /// The trackpad gives a resting touch back at the very spot it ended.
        let elsewhere: Bool
    }

    var uncovered: Uncovered? {
        guard case let .hidden(_, .byALanding(uncovered)) = state else { return nil }
        return uncovered
    }

    struct Uncovered: Equatable {
        let at: Instant
        let by: [Position]
    }

    /// The stream gap it was down across. Its touch's number went in the gap, so no report can
    /// name it again.
    var gap: Instant?

    /// On the finger, never a group: a lift regroups the rest into a stroke that must not cross
    /// again, while a finger landing later in the chain is still free to tap.
    var crossed: Instant?

    /// A hand crosses once, so the fingers left down when a move ends begin nothing.
    var handCrossed: Instant?

    /// Already on the glass when first heard, at start or after a gap, so it can never tap.
    var alreadyDown = false

    /// Ever of a press, so it can never tap. Not `held`, the press under way.
    var wasPressed = false

    /// Stamped as the contact leaves the glass; false on the glass's own copy.
    public internal(set) var held = false

    /// Its origin and landing, or where and when its last press went down or came up.
    private(set) var slideOrigin: Position
    private(set) var slideSince: Instant

    /// A literal fixture; nothing checks the fields against each other.
    public init(
        id: ID, trackpad: TrackpadNumber, size: Size, origin: Position, position: Position,
        landed: Instant, lifted: Instant?, travel: Millimetres
    ) {
        self.id = id
        self.trackpad = trackpad
        self.size = size
        self.origin = origin
        self.position = position
        self.landed = landed
        state = lifted.map { .lifted(at: $0) } ?? .down
        self.travel = travel
        slideOrigin = origin
        slideSince = landed
    }

    /// What crossings are measured by. Not `travel`, which judges a tap from where it landed.
    var slide: Displacement { position - slideOrigin }

    /// At least one.
    static func slide(of contacts: [Contact]) -> Slide {
        Slide(
            Displacement(averaging: contacts.map(\.slide)),
            since: contacts.map(\.slideSince).min()!
        )
    }

    mutating func startSlide(at now: Instant) {
        slideOrigin = position
        slideSince = now
    }
}

extension Contact {
    init(_ id: ID, landing sample: Sample, at time: Instant) {
        self.init(
            id: id, trackpad: sample.trackpad, size: sample.size,
            origin: sample.position, position: sample.position,
            landed: time, lifted: nil, travel: 0
        )
        touch = sample.touch
    }

    mutating func move(to position: Position) {
        self.position = position
        travel = max(travel, origin.distance(to: position))
    }

    /// As if it had landed there; its landing stays.
    mutating func measureAgain(from position: Position, at now: Instant) {
        origin = position
        slideOrigin = position
        slideSince = now
        travel = 0
    }

    /// Kept for its touch to come back however long that takes.
    var isHidden: Bool {
        if case .hidden = state { true } else { false }
    }

    var isLeftOut: Bool {
        if case .leftOut = state { true } else { false }
    }

    var isReported: Bool {
        state == .down
    }

    func isOf(_ sample: Sample) -> Bool {
        touch == sample.touch && trackpad == sample.trackpad
    }

    /// Exact, never within a distance: only the trackpad giving back its own report repeats it to
    /// the last digit, and a finger landing again nearby must read as a landing.
    func isGivenBack(by sample: Sample) -> Bool {
        trackpad == sample.trackpad && position == sample.position
    }

    /// Begun and ended in one sensor frame, it never landed: a repeated lift or a hidden finger.
    var endedWithinAFrame: Bool {
        ended.map { $0 - landed <= Glass.frame } ?? false
    }

    func isSame(as other: Contact) -> Bool {
        id == other.id
    }
}
