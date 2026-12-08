import Foundation
// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import struct Recognition.Millimetres
import class SwiftUI.ImageRenderer
import struct SwiftUI.ProposedViewSize
import struct SwiftUI.Text
import Testing

/// What the readout's line measures, rendered: every statement draws at one height, the standing
/// readings reserve no icon box, and the longest statement fits beside the icon at the pad's width.
/// A hostless run answers `String(localized:)` with its own key, so widths are of the key text and
/// no claim about any translation. Which recognition changes what the line says is
/// `StatementTests`.
@MainActor
@Suite struct ReadoutTests {
    // MARK: - What it draws

    /// The crossfade puts one statement exactly on top of another, which reads as a replacement
    /// only if they are the same size. Rendered at the width the page gives it: a circle stacked
    /// beside the icon's glyphs takes the width it is proposed.
    @Test func everyStatementDrawsAtTheSameHeight() throws {
        let heights = everyKind.map { drawnHeight(of: $0) }

        #expect(Set(heights).count == 1, "the row changes height between statements: \(heights)")
        // Generous: it catches a row that grew by an order of magnitude, not by a point.
        #expect(try #require(heights.first) < 40)
    }

    /// `Readout` centres what this row measures, so an empty reserved box would shift the centred
    /// text off the pad's true centre by half its width.
    @Test func standingReadingsDrawNoIconGutter() {
        let now = Date()
        let standing: [Statement] = [
            Statement(said: now, heard: now, kind: .invitation),
            Statement(said: now, heard: now, kind: .disabled(Self.longestReason)),
        ]

        for statement in standing {
            #expect(
                drawnWidth(of: statement) == bareTextWidth(of: statement.sentence),
                "\(statement.kind) draws wider than its own words — an icon gutter is still reserved"
            )
        }
    }

    /// `lineLimit(1)` guarantees one line, not that it is readable: a truncated reading is worse
    /// than none, and a clipped row measures shorter than its sentence, which breaks `Readout`'s
    /// centring.
    @Test func everyKindFitsBesideTheIcon() {
        let widths = everyKind.map { drawnWidth(of: $0) }

        #expect(widths.allSatisfy { $0 <= Pad.Glass.full.width })
    }

    private var everyKind: [Statement] {
        let now = Date()
        return [
            Statement(said: now, heard: now, kind: .invitation),
            Statement(said: now, heard: now, kind: .counting(Gesture.tap(fingers: 3, count: 2))),
            Statement(said: now, heard: now, kind: .fired(Gesture.tap(fingers: 3, count: 2))),
            Statement(said: now, heard: now, kind: .strayed(Millimetres(18))),
            Statement(said: now, heard: now, kind: .disabled(Self.longestReason)),
        ]
    }

    /// The only line the readout gives while the app is not reading: the banner says the rest.
    private static var longestReason: String {
        Readout.starting
    }

    private func drawnHeight(of statement: Statement) -> CGFloat {
        rendered(statement, proposing: ProposedViewSize(width: Pad.Glass.full.width, height: nil)).height
    }

    private func drawnWidth(of statement: Statement) -> CGFloat {
        rendered(statement, proposing: .unspecified).width
    }

    private func rendered(_ statement: Statement, proposing size: ProposedViewSize) -> CGSize {
        let renderer = ImageRenderer(
            content: Readout.StatementLabel(statement: statement, deadline: { nil }))
        renderer.proposedSize = size
        return renderer.nsImage?.size ?? .zero
    }

    /// Independent of `Readout.StatementLabel`, so it is an outside reading to check against.
    private func bareTextWidth(of sentence: String) -> CGFloat {
        let renderer = ImageRenderer(content: Text(sentence))
        renderer.proposedSize = .unspecified
        return renderer.nsImage?.size.width ?? .zero
    }
}
