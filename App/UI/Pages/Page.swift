import Foundation
import Mappings

/// A destination in the sidebar, and what fills the window beside it. Pages come from the offer and
/// the utilities enum, so nothing is listed twice.
enum Page: Hashable {
    case gesture(fingers: Int)
    case utility(Utility)

    enum Utility: CaseIterable {
        case tapTest
        case general
    }

    static let opening = Page.utility(.tapTest)

    static let gestures = Offered.fingers.map(Page.gesture)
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
        default: fatalError("Page.title has no entry for \(fingers) fingers — add one when Offered.fingers changes.")
        }
    }
}

extension Page.Utility {
    var title: String {
        switch self {
        case .tapTest: String(localized: "Tap Test", comment: "Sidebar title for the tap-test utility page.")
        case .general: String(localized: "General", comment: "Sidebar title for the general-settings utility page.")
        }
    }

    var symbol: String {
        switch self {
        case .tapTest: "hand.tap"
        case .general: "gearshape"
        }
    }
}
