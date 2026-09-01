import Recognition
import Recordings
import SwiftUI
import Trackpads

/// The window's detail pane: the page showing, and the banner above it while something is wrong.
/// The banner sits outside the page's identity, so opening another page does not restart it.
/// No `default:` case: a new `Page` must stop this compiling until its view exists.
/// Anchored to the top, not centred: a page's first element starts at the same height.
struct DetailPane: View {
    let page: Page
    let trackpadMonitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening
    let permission: AccessibilityPermission
    let settingsStore: SettingsStore
    let boundActions: BoundActions
    /// General's alone, carried through here because this is the one view every page is opened
    /// inside.
    let recording: Recording.Writer?

    var body: some View {
        // No spacing stated: the stack's own gap is the only air a page gets under the strip.
        VStack {
            // Shown whatever the switch says: a banner that left with the switch would hide the
            // permission exactly when it is being read.
            if !permission.isTrusted {
                PermissionBanner()
            }
            opened
                // A page is a destination: an identity apiece makes opening one start it afresh.
                .id(page)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .onAppearOrActivate {
            Task { await permission.askAgain() }
        }
    }

    @ViewBuilder private var opened: some View {
        switch page {
        case let .gesture(fingers):
            GesturePage(
                fingers: fingers,
                multiTapInterval: settingsStore.settings.thresholds.multiTapInterval,
                boundActions: boundActions)
        case .utility(.tapTuning):
            TapTuningPage(
                monitor: trackpadMonitor, reported: reported, listening: listening,
                settingsStore: settingsStore
            )
        case .utility(.general):
            GeneralPage(settingsStore: settingsStore, recording: recording)
        }
    }
}
