import Foundation
import struct Recognition.Gesture

/// A destination in the sidebar.
enum Page: Hashable {
    case gesture(fingers: Int)
    case utility(Utility)

    enum Utility: CaseIterable {
        case tuning
        case general
    }

    static let gestures = OfferedGestures.fingerCounts.map(Page.gesture)
    static let utilities = Utility.allCases.map(Page.utility)

    /// A gesture, since binding one is what the app is for. Offering none traps.
    static let opening = gestures[0]

    var title: String {
        switch self {
        case let .gesture(fingers): Gesture.title(fingers: fingers)
        case let .utility(utility): utility.title
        }
    }

    /// A locale-independent name for the row, never shown. An `accessibilityIdentifier` replaces
    /// the same attribute on every descendant, so it is set on the row's own element.
    var rowID: String {
        switch self {
        case let .gesture(fingers): "row.gesture.\(fingers)"
        case .utility(.tuning): "row.utility.tuning"
        case .utility(.general): "row.utility.general"
        }
    }
}

extension Page.Utility {
    var title: String {
        switch self {
        case .tuning: String(localized: "Tuning", comment: "Sidebar title for the Tuning utility page.")
        case .general: String(localized: "General", comment: "Sidebar title for the general-settings utility page.")
        }
    }
}
