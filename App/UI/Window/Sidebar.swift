import AppKit
import SwiftUI

/// The pages, hosted inside the window's sidebar item: gestures first, then utilities.
struct Sidebar: View {
    @Environment(Selection.self) private var selection

    /// What VoiceOver calls the sidebar. Put on the pane by `Window`, not on this view:
    /// `NSSplitViewItem` wraps the hosting view, and that wrapper is the element VoiceOver reaches.
    static let spoken = String(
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
            Row(page: page)
        }
    }
}

/// One row: an icon against the title, and a mark where the gesture has an action that runs. The
/// mark is one bit at a fixed trailing offset; a name would overrun the row at this width.
private struct Row: View {
    let page: Page

    /// Observed, not copied, so the row stays in step with the store.
    @Environment(BoundActions.self) private var boundActions


    var body: some View {
        HStack {
            PageIcon(page: page)
                .accessibilityHidden(true)
            Text(page.title)
                // One element, announced once. The icon is left out: a combined element's frame
                // would put the icon's colours inside the rectangle the contrast audit samples.
                .accessibilityElement(children: .combine)
                .accessibilityValue(spoken)
                .accessibilityIdentifier(page.rowID)
            Spacer(minLength: 0)
            if hasRunningAction {
                Sidebar.Mark()
            }
        }
    }

    private var hasRunningAction: Bool {
        guard case let .gesture(fingers) = page else { return false }
        return Sidebar.hasRunningAction(on: fingers, in: boundActions)
    }

    private var spoken: String {
        hasRunningAction ? Separator.spoken(page.title, Sidebar.Mark.spoken) : page.title
    }
}

extension Sidebar {
    /// Whether a gesture page has an action that runs: the same answer the performer acts on, so
    /// the mark and the firing cannot disagree. A binding macOS has, or on a hidden row, runs
    /// nothing.
    @MainActor
    static func hasRunningAction(on fingers: Int, in boundActions: BoundActions) -> Bool {
        OfferedGestures.gestures(fingers: fingers)
            .contains { boundActions.status(of: $0)?.isRunning == true }
    }
}

/// What a gesture row draws beside its title: that something runs here. The label's own colour,
/// never the accent: a coloured dot reads as unread in macOS, and the sidebar turns a selected
/// row's contents white, where an accent dot would sink into the fill.
extension Sidebar {
    struct Mark: View {
        private static let size: CGFloat = 8

        static let spoken = String(
            localized: "Actions set",
            comment: """
                Read out after a gesture's title on its sidebar row — "Three Fingers, Actions \
                set" — while an action on that gesture runs. Never drawn on screen: the row draws \
                a dot instead.
                """)

        var body: some View {
            Circle()
                .fill(.primary)
                .frame(width: Self.size, height: Self.size)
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
        case .tuning: "hand.tap"
        case .general: "gearshape"
        }
    }
}
