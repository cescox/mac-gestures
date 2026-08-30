import AppKit
import SwiftUI

/// The pages, hosted inside the window's sidebar item: gestures first, then utilities.
struct Sidebar: View {
    let show: (Page) -> Void

    /// Optional because clicking below the last row selects nothing; the page showing does not
    /// change then.
    @State private var selection: Page? = .opening

    /// What VoiceOver calls the sidebar. Put on the pane by `Window`, not on this view:
    /// `NSSplitViewItem` wraps the hosting view, and that wrapper is the element VoiceOver reaches.
    static let name = String(
        localized: "Pages",
        comment: """
            The name VoiceOver reads for the window's sidebar, which holds one row per page \
            — the gestures the app offers, then the utility pages under them. Named for what it \
            holds rather than "Sidebar", as macOS names its own.
            """
    )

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

/// The icon aligns with the title, not the block or a baseline: centring on the block sinks it
/// as lines are added.
private struct Row: View {
    let page: Page

    private static let nothingBound = String(
        localized: "No actions set",
        comment: "Shown under a gesture row in the sidebar when no action is bound to it yet."
    )


    var body: some View {
        HStack(alignment: .rowTitle) {
            PageIcon(page: page)
                .alignmentGuide(.rowTitle) { $0[VerticalAlignment.center] }
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(page.title)
                    .alignmentGuide(.rowTitle) { $0[VerticalAlignment.center] }
                if case let .gesture(fingers) = page {
                    actions(fingers)
                }
            }
            // One element, announced once. The icon is left out: a combined element's frame
            // would put the icon's colours inside the rectangle the contrast audit samples.
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(page.rowID)
        }
    }

    @ViewBuilder private func actions(_ fingers: Int) -> some View {
        let lines = Self.bound(fingers: fingers)

        if lines.isEmpty {
            Text(Self.nothingBound).font(.caption).foregroundStyle(.secondary)
        } else {
            let counts = Self.counts
            VStack(alignment: .leading) {
                ForEach(lines, id: \.taps) { line in
                    HStack {
                        Text(Taps.label(line.taps))
                            .frame(width: counts.width, alignment: .leading)
                        Text(line.action)
                    }
                }
            }
            .font(counts.drawn)
            .foregroundStyle(.secondary)
        }
    }

    /// The column a tap count sits in, so action names start on the same edge in every row.
    private static var counts: Column {
        Column(
            font: .preferredFont(forTextStyle: .caption1),
            labels: Catalogue.tapCounts.map { Taps.label($0) }
        )
    }

    /// Empty on purpose: no action exists to bind yet, so every row draws its empty state.
    private static func bound(fingers: Int) -> [(taps: Int, action: String)] { [] }
}

/// A page's icon: fingertips on the accent colour for a gesture, its symbol on grey for a utility.
private struct PageIcon: View {
    /// The tile System Settings draws a sidebar row's icon in.
    static let tile: CGFloat = 20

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

    /// A tap as marks on the glass: the gesture page's hand, at its own scale to fill the tile.
    private struct Fingertips: View {
        let count: Int

        /// How far the widest hand stops short of the tile's edge, as a fraction of it.
        private static let inset: CGFloat = 0.06

        /// Share of the gap between fingertips a dot fills: above it they crowd into one mark.
        private static let dot: CGFloat = 0.72

        var body: some View {
            GeometryReader { geometry in
                // The widest hand fills the tile and every count shares that scale, so fewer
                // fingers draw a narrower hand rather than a stretched one.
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
    }
}

private extension VerticalAlignment {
    enum RowTitle: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[VerticalAlignment.center]
        }
    }

    static let rowTitle = VerticalAlignment(RowTitle.self)
}
