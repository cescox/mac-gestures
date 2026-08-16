/// What a recording asserts the hand did: a gesture with its count, or the statement that nothing
/// countable was performed.
///
/// Recogniser-free by definition, so a score against a claim is never a tautology.
public enum Claim: Equatable, Sendable {
    case counted(Counted)
    case uncounted(Uncounted)

    /// Fingers and taps, not a gesture: a gesture is the recogniser's word, this is what the hand
    /// did.
    public struct Counted: Equatable, Sendable {
        public let fingers: Int
        public let taps: Int
        public let times: Int
        public let established: Established
        /// Reported botched by the person who made the run: no rate may be quoted from its frames.
        public let botched: Bool

        /// What the glass should show if the claim is honest: a double tap is two bursts.
        public var bursts: Int { times * taps }

        public init(
            fingers: Int, taps: Int, times: Int, established: Established, botched: Bool = false
        ) {
            self.fingers = fingers
            self.taps = taps
            self.times = times
            self.established = established
            self.botched = botched
        }
    }

    public enum Established: Sendable {
        case stated
        case readBack
        case recalled
    }

    /// How a stretch with nothing countable in it was performed; this admits it as evidence.
    public enum Uncounted: Sendable {
        case provocation
        case stagedNormality
        case incidental
    }
}
