/// How far fingers have gone together, each from where it last started anew, and since when.
public struct Slide: Equatable, Sendable {
    public let displacement: Displacement
    /// The earliest of their starts: a landing, a press going down or coming up, or a return.
    public let since: Instant

    public init(_ displacement: Displacement, since: Instant) {
        self.displacement = displacement
        self.since = since
    }
}
