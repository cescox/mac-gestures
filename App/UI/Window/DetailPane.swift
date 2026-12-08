import Recognition
import SwiftUI

/// The window's detail pane: the page that is showing, and above it the banner while the app is
/// doing nothing. The banner is here because every page needs it; it sits outside the page's
/// identity, so opening another page does not restart it. The permission is asked about
/// whenever a page opens and the app comes forward, in a fresh process each time. No `default:`
/// case: a new `Page` must stop this compiling until its view exists.
struct DetailPane: View {
    @Environment(Selection.self) private var selection
    @Environment(Permission.self) private var permission
    @Environment(Listening.self) private var listening

    var body: some View {
        // The stack's own gap is the whole distance from the strip to a page, whose first box is
        // flush.
        VStack {
            // The same state the menu bar reports, so the permission shows whatever the switch
            // says.
            if let banner = StatusBanner.Kind(listening.state) {
                // Above the page: a page with nothing pinned takes back its form's top margin,
                // which would otherwise draw over the strip's lower half.
                StatusBanner(kind: banner)
                    .zIndex(1)
            }
            opened
                // A page is a destination: an identity apiece makes opening one start it afresh.
                .id(selection.page)
        }
        .onAppearOrActivate {
            Task { await permission.readAgain() }
        }
    }

    @ViewBuilder private var opened: some View {
        switch selection.page {
        case let .gesture(fingers):
            GesturePage(fingers: fingers)
        case .utility(.tuning):
            TuningPage()
        case .utility(.general):
            GeneralPage()
        }
    }
}
