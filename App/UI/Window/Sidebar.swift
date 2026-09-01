import AppKit
import struct Recognition.Gesture
import SwiftUI

/// The pages, hosted inside the window's sidebar item: gestures first, then utilities.
struct Sidebar: View {
    /// Carried only so a row can draw itself; observed, never copied.
    let boundActions: BoundActions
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
            Row(page: page, boundActions: boundActions)
        }
    }
}

/// One row: an icon against the title, and a mark where the gesture has something bound. The
/// mark is one bit at a fixed trailing offset; a name would overrun the row at this width.
private struct Row: View {
    let page: Page
    let boundActions: BoundActions


    var body: some View {
        HStack {
            PageIcon(page: page)
                .accessibilityHidden(true)
            Text(page.title)
                // One element, announced once. The icon is left out: a combined element's frame
                // would put the icon's colours inside the rectangle the contrast audit samples.
                .accessibilityElement(children: .combine)
                .accessibilityValue(Self.announced(page, set: set))
                .accessibilityIdentifier(page.rowID)
            Spacer(minLength: 0)
            if set > 0 {
                Mark()
            }
        }
    }

    private var set: Int {
        guard case let .gesture(fingers) = page else { return 0 }
        return OfferedGestures.tapCounts.count { boundActions[Gesture(fingers: fingers, taps: $0)] != nil }
    }

    /// Says the count outright, which the mark cannot.
    private static func announced(_ page: Page, set: Int) -> String {
        guard case .gesture = page else { return page.title }
        return String(
            localized: "\(page.title), \(actions(set))",
            comment: """
                What VoiceOver reads for a gesture's sidebar row, as "Three Fingers, 3 actions \
                set". The page's title for the finger count, then how many of its tap counts have \
                an action. Never drawn on screen: the row draws a mark instead.
                """
        )
    }

    private static func actions(_ count: Int) -> String {
        count == 0
            ? String(
                localized: "No actions set",
                comment: "Read out for a gesture's sidebar row when no action is bound to it yet.")
            : String(
                localized: "\(count) actions set",
                comment: """
                    How many of a gesture's tap counts have an action, read out as part of its \
                    sidebar row — "3 actions set". Never drawn on screen.
                    """)
    }
}

/// What a gesture row draws beside its title: that something is bound here. The label's own
/// colour, never the accent: a coloured dot reads as unread in macOS, and the sidebar turns a
/// selected row's contents white, where an accent dot would sink into the fill.
private struct Mark: View {
    private static let size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(.primary)
            .frame(width: Self.size, height: Self.size)
            .accessibilityHidden(true)
    }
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
            .padding(2)
        }
    }
}
