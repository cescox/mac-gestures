import Recognition
import Recordings
import SwiftUI
import Trackpads

/// The window's detail pane: the page that is showing, and above it the banner while something is
/// wrong.
/// The banner sits outside the page's identity, so opening another page does not restart it.
/// No `default:` case: a new `Page` must stop this compiling until its view exists.
struct DetailPane: View {
    let selection: Selection
    let trackpadMonitor: TrackpadMonitor
    let reported: Reported
    let listening: Listening
    let permission: AccessibilityPermission
    let settingsStore: SettingsStore
    let boundActions: BoundActions
    let systemGestures: SystemGestures
    /// General's alone, carried through here because this is the one view every page is opened
    /// inside.
    let recording: Recording.Writer?

    var body: some View {
        // The stack's own gap is the whole distance from the strip to a page, whose first box is
        // flush.
        VStack {
            // Shown whatever the switch says: a banner that left with the switch would hide the
            // permission exactly when it is being read.
            if !permission.isTrusted {
                PermissionBanner()
            }
            opened
                // A page is a destination: an identity apiece makes opening one start it afresh.
                .id(selection.page)
        }
        .onAppearOrActivate {
            Task { await permission.askAgain() }
        }
    }

    @ViewBuilder private var opened: some View {
        switch selection.page {
        case let .gesture(fingers):
            GesturePage(
                fingers: fingers,
                multiTapInterval: settingsStore.settings.thresholds.multiTapInterval,
                isMultiTapOn: settingsStore.settings.thresholds.isMultiTapOn,
                boundActions: boundActions, systemGestures: systemGestures)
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
