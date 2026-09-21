import AppKit
import SwiftUI

/// The pages, hosted inside the window's sidebar item: gestures first, then utilities.
struct Sidebar: View {
    let settingsStore: SettingsStore

    @Environment(Selection.self) private var selection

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
            Row(page: page, isMultiTapOn: settingsStore.settings.thresholds.isMultiTapOn)
        }
    }
}

/// One row: an icon against the title, and a mark where the gesture has an action that runs. The
/// mark is one bit at a fixed trailing offset; a name would overrun the row at this width.
private struct Row: View {
    let page: Page
    let isMultiTapOn: Bool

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
                .accessibilityValue(Self.announced(page, actions))
                .accessibilityIdentifier(page.rowID)
            Spacer(minLength: 0)
            if actions.running > 0 {
                Sidebar.Mark()
            }
        }
    }

    private var actions: Sidebar.Actions {
        guard case let .gesture(fingers) = page else { return Sidebar.Actions(bound: 0, usedByMacOS: 0) }
        return Sidebar.Actions(on: fingers, in: boundActions, isMultiTapOn: isMultiTapOn)
    }

    /// Says the counts outright, set and running, which the mark cannot both draw.
    private static func announced(_ page: Page, _ actions: Sidebar.Actions) -> String {
        guard case .gesture = page else { return page.title }
        return Announcement.joined(page.title, spoken(actions))
    }

    /// Where macOS is using some of what is set, says so after the count: the count alone promises
    /// more than runs.
    private static func spoken(_ actions: Sidebar.Actions) -> String {
        if actions.bound == 0 {
            return String(
                localized: "No actions set",
                comment: "Read out for a gesture's sidebar row when no action is bound to it yet.")
        }
        let bound = String(
            localized: "\(actions.bound) actions set",
            comment: """
                How many of a page's gestures have an action, read out as part of its sidebar \
                row — "3 actions set". Never drawn on screen: the row draws a mark instead.
                """)
        if actions.usedByMacOS == 0 { return bound }
        return String(
            localized: "\(bound), \(actions.usedByMacOS) used by macOS",
            comment: """
                Read out as part of a gesture's sidebar row while macOS is using some of what is \
                set — "3 actions set, 1 used by macOS". The first value is the count already in \
                words, the second how many of those macOS is using right now. Never drawn on \
                screen: the row draws a mark for the ones that run.
                """)
    }
}

extension Sidebar {
    /// How many of a page's rows have an action, and how many of those macOS is using. A row the
    /// Multiple taps switch hides counts as neither.
    struct Actions: Equatable {
        let bound: Int
        let usedByMacOS: Int
        var running: Int { bound - usedByMacOS }

        init(bound: Int, usedByMacOS: Int) {
            self.bound = bound
            self.usedByMacOS = usedByMacOS
        }

        /// Counted from the store's answers, the same ones the performer acts on, so the mark and
        /// the firing cannot disagree.
        @MainActor
        init(on fingers: Int, in boundActions: BoundActions, isMultiTapOn: Bool) {
            let answers = OfferedGestures.boxes(fingers: fingers)
                .flatMap { $0.shown(isMultiTapOn: isMultiTapOn) }
                .compactMap { boundActions.status(of: $0) }
            bound = answers.count
            usedByMacOS = answers.count(where: \.isWithheld)
        }
    }
}

/// What a gesture row draws beside its title: that something runs here. The label's own colour,
/// never the accent: a coloured dot reads as unread in macOS, and the sidebar turns a selected
/// row's contents white, where an accent dot would sink into the fill.
extension Sidebar {
    struct Mark: View {
        private static let size: CGFloat = 8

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
