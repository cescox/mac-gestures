import Foundation
import Recordings
import Testing

/// What every recording holds, whatever it is evidence about: properties of the files, nothing
/// replayed.
@Suite struct RecordingTests {
    /// `NSTouch.isResting` never fired in any recording that could have seen it.
    ///
    /// The count of recordings carrying the field is asserted, so one losing it fails here instead
    /// of weakening the claim. Newer recordings cannot carry it: build nothing on the flag.
    @Test func noRecordingThatCouldSeeSystemRestingEverSawIt() throws {
        var carried = 0
        for recording in Recording.all {
            guard let resting = try recording.systemRestingContacts() else { continue }
            carried += 1
            #expect(resting == 0, "\(recording.name)")
        }

        #expect(carried == 13)
    }

    /// The cheapest failure when a file is truncated, a line malformed, or the format moves without
    /// the reader.
    @Test func everyRecordingDecodes() throws {
        for recording in Recording.all {
            #expect(try !recording.frames().isEmpty, "\(recording.name)")
        }
    }

    /// The completeness gate: a recording claiming nothing is a file, not evidence, and fails on
    /// arrival.
    @Test func everyRecordingCarriesAClaim() throws {
        for recording in Recording.all {
            let declaration = try #require(try recording.declaration(), "\(recording.name)")
            #expect(!declaration.claims.isEmpty, "\(recording.name)")
        }
    }

    /// The sweeps pool their taps from these, so the count is their population; a derivation that
    /// silently returned fewer would otherwise go unnoticed.
    @Test func tenRecordingsWereCutOutOfTheFirstSitting() throws {
        #expect(try Recording.cut(from: "counted-taps").count == 10)
    }

    @Test func everyRecordingNamedForASizeDeclaresIt() throws {
        let sized = Recording.all.filter { $0.name.contains("156x110") }
        #expect(!sized.isEmpty)
        for recording in sized {
            let declaration = try #require(try recording.declaration(), "\(recording.name)")
            #expect(
                declaration.trackpads.contains {
                    $0.size.width.rounded() == 156 && $0.size.height.rounded() == 110
                },
                "\(recording.name)"
            )
        }
    }
}
