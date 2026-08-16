import Foundation
import Frames

/// What a recording declares about itself: the machine's attestations, a note and the claims.
///
/// The last line of the file: nothing in it is knowable before the run ends, and frames are
/// appended as they arrive so an interrupted run keeps everything.
public struct Declaration: Sendable {
    /// One trackpad the recording carries, and the size that turns its normalised positions into
    /// millimetres. The number is the stream's own; it cannot be joined to a device in the
    /// registry.
    public struct Trackpad: Sendable {
        public let number: TrackpadNumber
        public let size: Size

        public init(number: TrackpadNumber, size: Size) {
            self.number = number
            self.size = size
        }
    }

    /// Where a recording came from, when it was cut out of a longer one.
    ///
    /// A cut is a judgement: nothing in the frames marks where one run ends, so anyone scoring a
    /// piece is entitled to go back to the parent and check.
    public struct Cut: Sendable {
        public let parent: String
        public let sha256: String
        public let lines: ClosedRange<Int>
        /// How the points were chosen, in a sentence.
        public let derived: String

        public init(parent: String, sha256: String, lines: ClosedRange<Int>, derived: String) {
            self.parent = parent
            self.sha256 = sha256
            self.lines = lines
            self.derived = derived
        }
    }

    public let recorded: Date
    /// The model and system version, nothing that names a person: recordings are published.
    public let machine: String
    public let trackpads: [Trackpad]
    /// First frame to last.
    public let seconds: TimeInterval
    /// Free text. Anything a score depends on belongs in the claims, not here.
    public let note: String
    /// Empty only between the run and the person saying what it was.
    public let claims: [Claim]
    public let cut: Cut?

    public init(
        recorded: Date, machine: String, trackpads: [Trackpad], seconds: TimeInterval,
        note: String, claims: [Claim] = [], cut: Cut? = nil
    ) {
        self.recorded = recorded
        self.machine = machine
        self.trackpads = trackpads
        self.seconds = seconds
        self.note = note
        self.claims = claims
        self.cut = cut
    }
}
