import Foundation
import Testing

@testable import Recordings

/// Which files the retention deletes, read off a directory a test owns. Caps measured in days are
/// checked with files dated in the past, never waited for.
@Suite struct DiskTests {
    @Test func aFileOlderThanTheRetentionIsDeleted() {
        let scratch = Scratch(); defer { scratch.remove() }
        let disk = Recording.Disk(in: scratch.directory, retention: Retention(days: 7))
        scratch.write(aged: 8, bytes: 10)
        scratch.write(aged: 1, bytes: 10)

        disk.prune()
        disk.waitUntilDone()

        #expect(scratch.files().count == 1)
    }

    /// A file can take longer than the retention to fill; aged by its name, it would be deleted the
    /// moment it closes, its last write with it.
    @Test func aFileIsAgedByItsLastWriteNotByWhenItWasOpened() {
        let scratch = Scratch(); defer { scratch.remove() }
        let disk = Recording.Disk(in: scratch.directory, retention: Retention(days: 7))
        scratch.write(opened: 8, lastWritten: 0, bytes: 10)

        disk.prune()
        disk.waitUntilDone()

        #expect(scratch.files().count == 1)
    }

    /// Three files of 100 bytes under a 250-byte cap, with room kept for a 50-byte file, leave the
    /// two newest.
    @Test func theOldestGoesFirstWhenTheRecordingIsOverItsSizeCap() {
        let scratch = Scratch(); defer { scratch.remove() }
        let disk = Recording.Disk(
            in: scratch.directory, retention: Retention(bytes: 250, fileBytes: 50))
        scratch.write(aged: 3, bytes: 100)
        scratch.write(aged: 2, bytes: 100)
        scratch.write(aged: 1, bytes: 100)

        disk.prune()
        disk.waitUntilDone()

        #expect(scratch.files().count == 2)
        #expect(disk.bytes() <= 250)
    }

    /// The file being written can grow to its full size without the recording passing the cap.
    @Test func theSizeCapKeepsRoomForTheFileBeingWritten() {
        let scratch = Scratch(); defer { scratch.remove() }
        let disk = Recording.Disk(
            in: scratch.directory, retention: Retention(bytes: 250, fileBytes: 100))
        scratch.write(aged: 3, bytes: 100)
        scratch.write(aged: 2, bytes: 100)
        scratch.write(aged: 1, bytes: 100)

        disk.prune()
        disk.waitUntilDone()

        #expect(scratch.files().count == 1)
    }

    /// Under a size cap that would keep all three, the oldest two are still too old.
    @Test func ageAndSizeAreBothApplied() {
        let scratch = Scratch(); defer { scratch.remove() }
        let disk = Recording.Disk(
            in: scratch.directory, retention: Retention(days: 2, bytes: 10_000, fileBytes: 100))
        scratch.write(aged: 5, bytes: 100)
        scratch.write(aged: 4, bytes: 100)
        scratch.write(aged: 1, bytes: 100)

        disk.prune()
        disk.waitUntilDone()

        #expect(scratch.files().count == 1)
    }
}
