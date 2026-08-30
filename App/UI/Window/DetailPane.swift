import Recognition
import SwiftUI
import Trackpads

/// The window's detail pane: the page that is showing, opened as the view built for it.
/// Every case is named, so adding a page stops this compiling until it has a view.
/// Anchored to the top, not centred: a page's first element must start at the same height on every
/// window.
struct DetailPane: View {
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
