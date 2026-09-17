import Observation

/// Which page the window is showing: one value the window owns, so the sidebar, the pane beside
/// it and a link on a page all read and write the same thing. A class because the two panes are
/// separate hosting controllers with no SwiftUI ancestor in common.
@MainActor
@Observable
final class Selection {
    var page: Page = .opening
}
