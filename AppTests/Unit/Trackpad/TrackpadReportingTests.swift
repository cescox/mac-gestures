import Foundation
import Testing
import Logging

/// How the app words the IORegistry for the log: the log cannot see a `Trackpad`.
@Suite @MainActor struct TrackpadReportingTests {
    /// Empty with a trackpad plainly attached means the sandbox hides the registry.
    @Test func anEmptyRegistryIsReportedRatherThanPassedOver() {
        let (log, lines) = collecting()

        log.report([Trackpad]())

        #expect(lines.count == 1)
        #expect(lines[0].contains("no trackpads"))
    }

    @Test func aTrackpadIsLoggedWithWhatTheRegistryKnowsAboutIt() throws {
        let (log, lines) = collecting()
        let trackpad = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 42),
            "Product": "Magic Trackpad",
            "Transport": "Bluetooth",
            "SerialNumber": "aa-bb-cc",
        ]))

        log.report([trackpad])

        #expect(lines.count == 1)
        for known in ["42", "Magic Trackpad", "Bluetooth", "aa-bb-cc"] {
            #expect(lines[0].contains(known), "\(known) is missing from \"\(lines[0])\"")
        }
    }

    /// A line that left out a missing serial would read as a shorter trackpad, not a quieter one.
    @Test func aFieldTheRegistryOmitsIsNamedRatherThanDropped() throws {
        let (log, lines) = collecting()
        let bare = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 7)]))

        log.report([bare])

        for absence in ["(no product name)", "(no transport)", "(no serial)"] {
            #expect(lines[0].contains(absence), "\(absence) is missing from \"\(lines[0])\"")
        }
    }

    @Test func everyAttachedTrackpadGetsItsOwnLine() throws {
        let (log, lines) = collecting()
        let one = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 1)]))
        let two = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 2)]))

        log.report([one, two])

        #expect(lines.count == 2)
    }

    /// A class, so the closure handed to `TrackpadLog` and the test see the same lines.
    private final class Lines {
        private var written: [String] = []

        var count: Int { written.count }
        subscript(index: Int) -> String { written[index] }

        func append(_ line: String) { written.append(line) }
    }

    private func collecting() -> (TrackpadLog, Lines) {
        let lines = Lines()
        return (TrackpadLog { [lines] in lines.append($0) }, lines)
    }
}
