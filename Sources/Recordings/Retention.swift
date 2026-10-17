import Foundation

/// How much of the past a `Recording` keeps: an age and a size, whichever binds first, and how big
/// one file grows before the next is opened. None affects recognition.
public struct Retention: Equatable, Sendable {
    /// The least time a file is kept after its last write. Checked only when a file fills and
    /// when recording is switched on.
    public let days: Int
    /// The most disk all files may take, the open one counted at its full size. Decimal, as
    /// Finder counts.
    public let bytes: Int
    /// How big one file grows before the next one is opened.
    public let fileBytes: Int

    public init(days: Int = 7, bytes: Int = 1_000_000_000, fileBytes: Int = 16 << 20) {
        self.days = days
        self.bytes = bytes
        self.fileBytes = fileBytes
    }
}
