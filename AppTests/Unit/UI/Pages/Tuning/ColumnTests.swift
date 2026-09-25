import AppKit
import Testing

/// The measuring a column does instead of stating a width. What a point of width is belongs to
/// AppKit, so no real metric is asserted. That a column is drawn in the font it measured is
/// structural: `drawn` is the only font a caller is given.
@Suite struct ColumnTests {
    private func column(_ labels: [String]) -> Column {
        Column(font: .systemFont(ofSize: 13), labels: labels)
    }

    @Test func theWidestLabelIsWhatSizesTheColumn() {
        #expect(column(["iii", "wwwwww"]).width == column(["wwwwww"]).width)
    }

    @Test func aLongerLabelNeverMeasuresNarrower() {
        #expect(column(["ww"]).width > column(["w"]).width)
    }

    @Test func noLabelsMeasureZero() {
        #expect(column([]).width == 0)
    }
}
