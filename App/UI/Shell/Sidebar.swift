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
                        Text(CountColumn.label(taps: line.taps))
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
/// `AppTests` writes the same strings out, because a UI test links against nothing in here.
private enum RowText {
    static let title = "rowTitle"
    static let detail = "rowDetail"
}

/// The column tap counts sit in, so action names start on one edge in every row.
/// Sized in the font the labels are drawn in: a stated width would guess at English at one text
/// size.
private enum CountColumn {
    /// Computed, not stored: an `NSFont` is not `Sendable`.
    static var font: NSFont { .preferredFont(forTextStyle: .caption1) }
    static let gap: CGFloat = 8

    static var width: CGFloat {
        (1...Offered.tapCeiling)
            .map { NSString(string: label(taps: $0)).size(withAttributes: [.font: font]).width }
            .max() ?? 0
    }

    /// How a tap count reads: "1 Tap", "2 Taps". The plural comes from the catalogue, never a
    /// `count == 1` test.
    /// Cannot move into a package target: a package never compiles a String Catalog, so the lookup
    /// returns its own key.
    static func label(taps count: Int) -> String {
        String(localized: "\(count) Taps")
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
            Image(systemName: utility.symbol).font(.system(size: 12, weight: .semibold))
        }
    }

    private var fill: Color {
        switch page {
        case .gesture: .accentColor
        case .utility: Color(nsColor: .systemGray)
        }
    }

    /// A tap as marks on the glass: one dot per finger, the middle of the hand reaching furthest.
    /// Idealised on purpose: real tap geometry merges into a smear at this size.
    private struct Fingertips: View {
        let count: Int

        /// How far the outermost dots sit inside the tile and how far the arc dips, as fractions of
        /// it.
        private static let inset: CGFloat = 0.06
        private static let arc: CGFloat = 0.26
        /// A dot takes this much of the room between two, so five stay five marks; a fixed size
        /// closes up as the count rises.
        private static let density: CGFloat = 0.72

        var body: some View {
            GeometryReader { geometry in
                let dot = Self.dot(for: count, across: geometry.size.width)
                ForEach(0..<count, id: \.self) { finger in
                    Circle()
                        .frame(width: dot, height: dot)
                        .position(
                            x: Self.x(finger, of: count) * geometry.size.width,
                            y: Self.y(finger, of: count) * geometry.size.height
                        )
                }
            }
            .padding(3)
        }

        private static func dot(for count: Int, across width: CGFloat) -> CGFloat {
            guard count > 1 else { return width * 0.2 }
            let spacing = width * (1 - 2 * inset) / CGFloat(count - 1)
            return spacing * density
        }

        private static func x(_ finger: Int, of count: Int) -> CGFloat {
            guard count > 1 else { return 0.5 }
            return inset + (1 - 2 * inset) * CGFloat(finger) / CGFloat(count - 1)
        }

        private static func y(_ finger: Int, of count: Int) -> CGFloat {
            guard count > 1 else { return 0.5 }
            let half = CGFloat(count - 1) / 2
            let fromCentre = abs(CGFloat(finger) - half) / half
            return 0.5 - arc / 2 + arc * fromCentre * fromCentre
        }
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
