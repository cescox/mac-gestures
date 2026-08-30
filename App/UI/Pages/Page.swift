import SwiftUI
import Trackpads

/// A destination in the sidebar, and what fills the window beside it. Pages come from the offer and
/// the utilities enum, so nothing is listed twice.
enum Page: Hashable {
    case gesture(fingers: Int)
    case utility(Utility)

    enum Utility: CaseIterable {
        case tapTuning
        case general
    }

    static let opening = Page.utility(.tapTuning)

    static let gestures = Catalogue.fingerCounts.map(Page.gesture)
    static let utilities = Utility.allCases.map(Page.utility)

    /// Title case, as macOS titles a navigation row. The count is spelled out: the row's icon
    /// already carries the number. One catalogue entry per count, never a spelled number glued to a
    /// noun: the two do not compose across languages.
    var title: String {
        switch self {
        case let .gesture(fingers): Self.title(forOfferedFingerCount: fingers)
        case let .utility(utility): utility.title
        }
    }

    /// No entry for a count nothing offers, on purpose: a page for one is a bug in the caller.
    private static func title(forOfferedFingerCount fingers: Int) -> String {
        switch fingers {
        case 3: String(localized: "Three Fingers", comment: "Sidebar title for the three-finger gesture page.")
        case 4: String(localized: "Four Fingers", comment: "Sidebar title for the four-finger gesture page.")
        case 5: String(localized: "Five Fingers", comment: "Sidebar title for the five-finger gesture page.")
        default: fatalError("Page.title has no entry for \(fingers) fingers — add one when Catalogue.fingerCounts changes.")
        }
    }
}

extension Page.Utility {
    var title: String {
        switch self {
        case .tapTuning: String(localized: "Tap Tuning", comment: "Sidebar title for the tap-tuning utility page.")
        case .general: String(localized: "General", comment: "Sidebar title for the general-settings utility page.")
        }
    }
}

/// The page that is showing, opened as the view built for it. Every case is named, so adding a page
/// stops this compiling until its view exists. Anchored to the top, not centred: the window resizes
/// in height, and two pages' first elements must begin at the same place.
struct Showing: View {
    let page: Page
    let trackpadMonitor: TrackpadMonitor
    let reported: Reported

    var body: some View {
        opened
            // A page is a destination, not a view that mutates into the next: its own identity
            // makes opening one start fresh instead of inheriting the last page's animation.
            .id(page)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private var opened: some View {
        switch page {
        case let .gesture(fingers):
            GesturePage(fingers: fingers)
        case .utility(.tapTuning):
            TapTuningPage(monitor: trackpadMonitor, reported: reported)
        case .utility(.general):
            // Not built yet; it names itself so that a click is visible.
            Text(page.title).foregroundStyle(.tertiary)
        }
    }
}
