import AppKit
import enum Recognition.Gesture
import SwiftUI

/// The pages, hosted inside the window's sidebar item: gestures first, then utilities.
struct Sidebar: View {
    /// Carried only so a row can draw itself; observed, never copied.
    let boundActions: BoundActions
    /// Whether what is bound is running, or macOS has it.
    let systemGestures: SystemGestures
    let selection: Selection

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
        List(selection: selected) {
            Section { rows(Page.gestures) }
            Section { rows(Page.utilities) }
        }
        .listStyle(.sidebar)
    }

    /// Optional because clicking below the last row selects nothing; the page showing does not
    /// change then, and the row stays selected, as System Settings' does.
    private var selected: Binding<Page?> {
        Binding(
            get: { selection.page },
            set: { if let page = $0 { selection.page = page } }
        )
    }

    private func rows(_ pages: [Page]) -> some View {
        ForEach(pages, id: \.self) { page in
            Row(page: page, boundActions: boundActions, systemGestures: systemGestures)
        }
    }
}

/// One row: an icon against the title, and a mark where the gesture has something bound. The
/// mark is one bit at a fixed trailing offset; a name would overrun the row at this width.
///
/// A gesture macOS is using gets the triangle: a dot there would say it runs.
private struct Row: View {
    let page: Page
    let boundActions: BoundActions
    let systemGestures: SystemGestures


    var body: some View {
        HStack {
            PageIcon(page: page)
                .accessibilityHidden(true)
            Text(page.title)
                // One element, announced once. The icon is left out: a combined element's frame
                // would put the icon's colours inside the rectangle the contrast audit samples.
                .accessibilityElement(children: .combine)
                .accessibilityValue(Self.announced(page, set: bound.count, taken: taken > 0))
                .accessibilityIdentifier(page.rowID)
            Spacer(minLength: 0)
            if let mark = Sidebar.Mark.Kind(set: bound.count, taken: taken) {
                Sidebar.Mark(kind: mark)
            }
        }
    }

    private var bound: [Gesture] {
        guard case let .gesture(fingers) = page else { return [] }
        return OfferedGestures.tapCounts.map { Gesture.taps(fingers: fingers, count: $0) }
            .filter { boundActions[$0] != nil }
    }

    private var taken: Int {
        bound.count { systemGestures.owner(of: $0) != nil }
    }

    /// Says the count outright, and whether macOS is using any of it, which the mark cannot.
    private static func announced(_ page: Page, set: Int, taken: Bool) -> String {
        guard case .gesture = page else { return page.title }
        let counted = String(
            localized: "\(page.title), \(actions(set))",
            comment: """
                What VoiceOver reads for a gesture's sidebar row, as "Three Fingers, 3 actions \
                set". The page's title for the finger count, then how many of its tap counts have \
                an action. Never drawn on screen: the row draws a mark instead.
                """
        )
        guard taken else { return counted }
        return String(
            localized: "\(counted), used by macOS",
            comment: """
                What VoiceOver reads for a gesture's sidebar row while a macOS setting is using \
                taps that have an action, as "Three Fingers, 2 actions set, used by macOS". The \
                value is the row's usual announcement; the page itself says which setting.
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

/// What a gesture row draws beside its title: a dot where something is bound, a triangle where
/// macOS is using it. The dot takes the label's colour, never the accent: an accent dot reads as
/// unread, and sinks into a selected row.
extension Sidebar {
    struct Mark: View {
        enum Kind {
            case set
            case taken

            /// Nil where nothing is bound. The triangle wins as soon as one binding is macOS's.
            init?(set: Int, taken: Int) {
                guard set > 0 else { return nil }
                self = taken > 0 ? .taken : .set
            }
        }

        let kind: Kind

        private static let size: CGFloat = 8

        var body: some View {
            Group {
                switch kind {
                case .set:
                    Circle()
                        .fill(.primary)
                        .frame(width: Self.size, height: Self.size)
                case .taken:
                    WarningSymbol()
                        .font(.caption)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// A page's icon: dots for a gesture, a plain symbol for a utility. A selected row turns both to
/// the label's colour, decided here so the two cannot drift apart.
private struct PageIcon: View {
    static let size: CGFloat = 20

    private static let symbolSize: CGFloat = 14

    let page: Page

    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        let selected = prominence == .increased
        Group {
            switch page {
            case let .gesture(fingers):
                GestureIcon(fingers: fingers, ink: selected ? .primary : .accentColor)
            case let .utility(utility):
                Image(systemName: Self.symbol(for: utility))
                    .font(.system(size: Self.symbolSize, weight: .medium))
                    .foregroundStyle(selected ? .primary : .secondary)
            }
        }
        .frame(width: Self.size, height: Self.size)
    }

    private static func symbol(for utility: Page.Utility) -> String {
        switch utility {
        case .tapTuning: "hand.tap"
        case .general: "gearshape"
        }
    }
}
