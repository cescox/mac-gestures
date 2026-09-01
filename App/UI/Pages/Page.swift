import Foundation

/// A destination in the sidebar.
enum Page: Hashable {
    case gesture(fingers: Int)
    case utility(Utility)

    enum Utility: CaseIterable {
        case tapTuning
        case general
    }

    static let gestures = OfferedGestures.fingerCounts.map(Page.gesture)
    static let utilities = Utility.allCases.map(Page.utility)

    /// A gesture, since binding one is what the app is for. Offering none traps.
    static let opening = gestures[0]

    /// Title case, as macOS titles a navigation row. The count is spelled out: the row's icon
    /// already carries the number. One title per count, never a spelled number glued to a noun: the
    /// two do not compose across languages.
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
        default: fatalError("Page.title has no entry for \(fingers) fingers — add one when OfferedGestures.fingerCounts changes.")
        }
    }

    /// A locale-independent name for the row, never shown. An `accessibilityIdentifier` replaces
    /// the same attribute on every descendant, so it is set on the row's own element.
    var rowID: String {
        switch self {
        case let .gesture(fingers): "row.gesture.\(fingers)"
        case .utility(.tapTuning): "row.utility.tapTuning"
        case .utility(.general): "row.utility.general"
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
