import AppKit
import Mappings
import SwiftUI

/// The pages, hosted inside the window's sidebar item: the offered gestures first, then the
/// utilities.
/// It owns which row is selected and says so; what that does to the window is the window's
/// business.
struct Sidebar: View {
    let show: (Page) -> Void

    /// Optional because clicking below the last row selects nothing; the page showing does not
    /// change then.
    @State private var selection: Page? = .opening

    var body: some View {
        List(selection: $selection) {
            Section { rows(Page.gestures) }
            Section { rows(Page.utilities) }
        }
        .listStyle(.sidebar)
        .onChange(of: selection) { _, page in
            if let page { show(page) }
        }
    }

    private func rows(_ pages: [Page]) -> some View {
        ForEach(pages, id: \.self) { page in
            Row(page: page)
        }
    }
}

/// One row: an icon against the title, and under a gesture, what it currently fires.
/// The icon aligns with the title, not the block or a baseline: a baseline anchors by whether the
/// icon contains text, and centring on the block sinks it as lines are added.
private struct Row: View {
    let page: Page

    var body: some View {
        HStack(alignment: .rowTitle, spacing: PageIcon.gap) {
            PageIcon(page: page)
                .alignmentGuide(.rowTitle) { $0[VerticalAlignment.center] }
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title)
                    .alignmentGuide(.rowTitle) { $0[VerticalAlignment.center] }
                    .accessibilityIdentifier(RowText.title)
                if case let .gesture(fingers) = page {
                    actions(fingers)
                        .accessibilityIdentifier(RowText.detail)
                }
            }
        }
        .padding(.vertical, 5)
    }

    /// One line per tap count that has an action, or a single line saying none has.
    @ViewBuilder private func actions(_ fingers: Int) -> some View {
        let lines = Self.bound(fingers: fingers)

        if lines.isEmpty {
            Text(Self.nothingBound).font(.caption).foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(lines, id: \.taps) { line in
                    HStack(spacing: CountColumn.gap) {
                        Text(Taps.label(line.taps))
                            .frame(width: CountColumn.width, alignment: .leading)
                        Text(line.action)
                    }
                }
            }
            .font(Font(CountColumn.font))
            .foregroundStyle(.secondary)
        }
    }

    /// What one finger count has bound, by tap count. Empty today: nothing exists to bind, so every
    /// row draws its empty state.
    private static func bound(fingers: Int) -> [(taps: Int, action: String)] { [] }

    /// What a gesture row says while nothing is bound. Not "no gestures set": a gesture exists
    /// whether or not an action hangs off it.
    private static let nothingBound = String(
        localized: "No actions set",
        comment: "Shown under a gesture row in the sidebar when no action is bound to it yet."
    )

}

/// Names for the two texts a row carries. Identifiers, not labels: for whoever drives the window,
/// not VoiceOver.
/// A UI test writes the strings out rather than reading them from here, or it would keep passing
/// after the promise broke.
private enum RowText {
    static let title = "rowTitle"
    static let detail = "rowDetail"
}

/// The column a tap count sits in, so action names start on one edge in every row.
/// Sized in the font the labels are drawn in, which is the object `Text` is handed.
private enum CountColumn {
    /// Computed, not stored: an `NSFont` is not `Sendable`.
    static var font: NSFont { .preferredFont(forTextStyle: .caption1) }
    static let gap: CGFloat = 8

    static var width: CGFloat {
        (1...Offered.tapCeiling)
            .map { NSString(string: Taps.label($0)).size(withAttributes: [.font: font]).width }
            .max() ?? 0
    }
}

/// A page's icon: fingertips on the accent colour for a gesture, its symbol on grey for a utility.
private struct PageIcon: View {
    /// Sized to match System Settings' own sidebar tile.
    static let tile: CGFloat = 20
    static let gap: CGFloat = 8

    let page: Page

    var body: some View {
        content
            .foregroundStyle(.white)
            .frame(width: Self.tile, height: Self.tile)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(fill))
    }

    @ViewBuilder private var content: some View {
        switch page {
        case let .gesture(fingers):
            Fingertips(count: fingers)
        case let .utility(utility):
            Image(systemName: Self.symbol(for: utility)).font(.system(size: 12, weight: .semibold))
        }
    }

    private var fill: Color {
        switch page {
        case .gesture: .accentColor
        case .utility: Color(nsColor: .systemGray)
        }
    }

    private static func symbol(for utility: Page.Utility) -> String {
        switch utility {
        case .tapTuning: "hand.tap"
        case .general: "gearshape"
        }
    }

    /// A tap as marks on the glass: the hand the gesture page's pad performs, drawn to fill the
    /// tile.
    /// The scale differs from the pad's, never the shape, so one finger count is not two pictures.
    private struct Fingertips: View {
        let count: Int

        /// How far the widest hand stops short of the tile's edge, as a fraction of it.
        private static let inset: CGFloat = 0.06

        var body: some View {
            GeometryReader { geometry in
                // The widest hand fills the tile and every count shares that scale, so three
                // fingers is a narrower hand than four.
                let widest = geometry.size.width * (1 - 2 * Self.inset)
                let dot = widest * HandDiagram.gap * Self.dot
                ForEach(Array(HandDiagram(fingers: count).fingertips.enumerated()), id: \.offset) { _, tip in
                    Circle()
                        .frame(width: dot, height: dot)
                        .position(
                            x: geometry.size.width / 2 + tip.dx * widest,
                            // Up is positive in a hand; a view lays out downward.
                            y: geometry.size.height / 2 - tip.dy * widest
                        )
                }
            }
            .padding(3)
        }

        /// How much of the gap between two fingertips a dot fills. Above it they crowd into one
        /// mark; well below, a hand reads as scattered dots.
        /// The icon's own, not the pad's: a mark that reads at one size need not read at the other.
        private static let dot: CGFloat = 0.72
    }
}

/// Ties a row's icon to its title, not the whole block or a text baseline.
private extension VerticalAlignment {
    enum RowTitle: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[VerticalAlignment.center]
        }
    }

    static let rowTitle = VerticalAlignment(RowTitle.self)
}
