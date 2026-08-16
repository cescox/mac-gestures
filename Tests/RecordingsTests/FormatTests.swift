import Foundation
import Testing
@testable import Recordings

/// The wire re-encodes what it decodes, byte for byte, over every shipped declaration.
@Suite struct FormatTests {
    @Test func everyShippedDeclarationReencodesToItsOwnBytes() throws {
        for recording in Recording.all {
            let line = try #require(try recording.linesAsWritten().last, "\(recording.name)")
            guard case let .declaration(declared) = try Format.line(from: Data(line.utf8)) else {
                Issue.record("\(recording.name): the last line is not a declaration")
                continue
            }

            let again = String(decoding: try Format.data(of: declared), as: UTF8.self)
            #expect(again == line, "\(recording.name)")
        }
    }

    @Test func claimsComeBackAsTheyWentIn() throws {
        let claims: [Claim] = [
            .counted(.init(fingers: 3, taps: 2, times: 20, established: .stated)),
            .counted(.init(fingers: 5, taps: 3, times: 27, established: .readBack, botched: true)),
            .counted(.init(fingers: 4, taps: 1, times: 7, established: .recalled)),
            .uncounted(.provocation),
            .uncounted(.stagedNormality),
            .uncounted(.incidental),
        ]
        let declaration = Declaration(
            recorded: Date(timeIntervalSince1970: 0), machine: "machine", trackpads: [],
            seconds: 1, note: "", claims: claims
        )

        let data = try Format.data(of: Format.Declared(declaration))
        guard case let .declaration(read) = try Format.line(from: data) else {
            Issue.record("a declaration did not read back as one")
            return
        }

        #expect(read.declaration.claims == claims)
    }
}
