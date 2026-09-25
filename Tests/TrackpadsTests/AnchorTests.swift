import Foundation
import Recognition
import Testing

@testable import Trackpads

/// The pair of clock readings an instant crosses through, with both clocks moved by hand.
@Suite struct AnchorTests {
    private static let read = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private static let anchor = Anchor(instant: 500, date: read)
    private static let tolerance = Anchor.tolerance

    @Test func anInstantCrossesThroughThePairAndBack() {
        let date = Self.anchor.date(of: 501.5)

        #expect(date == Self.read.addingTimeInterval(1.5))
        #expect(Self.anchor.instant(of: date) == 501.5)
    }

    /// A report's latency leaves the stream's stamp and the reader's clock a little apart on every
    /// read.
    @Test func thePairAgreesWithAReadWithinTheTolerance() {
        let now = Self.read.addingTimeInterval(1)

        #expect(Self.anchor.agrees(with: Instant(501) + Self.tolerance / 2, at: now))
        #expect(Self.anchor.agrees(with: Instant(501) - Self.tolerance / 2, at: now))
    }

    /// The line is past the tolerance, not at it. Taken at both clocks' origins, so every figure is
    /// exact.
    @Test func thePairAgreesWithAReadExactlyAtTheTolerance() {
        let origin = Date(timeIntervalSinceReferenceDate: 0)
        let anchor = Anchor(instant: 0, date: origin)

        #expect(anchor.agrees(with: Instant(0) + Self.tolerance, at: origin))
        #expect(anchor.agrees(with: Instant(0) - Self.tolerance, at: origin))
    }

    @Test func thePairDisagreesWithAStreamRunningAheadPastTheTolerance() {
        let now = Self.read.addingTimeInterval(1)

        #expect(!Self.anchor.agrees(with: Instant(501) + Self.tolerance * 2, at: now))
    }

    /// The stream's clock stops while the machine sleeps and the reader's runs on, so the first
    /// read after waking finds the reader ahead of the pair.
    @Test func thePairDisagreesWithAReadAfterASleep() {
        let now = Self.read.addingTimeInterval(60)

        #expect(!Self.anchor.agrees(with: 501, at: now))
    }
}
