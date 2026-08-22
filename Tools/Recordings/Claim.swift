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

    /// How the count was established, in the words a person types and reads back. `Format` keeps
    /// its own copy for the wire, so a recording written now still decodes when this type changes.
    public enum Established: String, CaseIterable, Sendable {
        case stated
        case readBack = "read-back"
        case recalled
    }

    /// The raw values are the words a person types; `Format` keeps its own copy for the wire.
    public enum Uncounted: String, CaseIterable, Sendable {
        case provocation
        case stagedNormality = "staged-normality"
        case incidental
    }
}
