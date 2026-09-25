import Recognition
import SwiftUI

/// The window's detail pane: the page that is showing, and above it the banner while something is
/// wrong.
/// The banner sits outside the page's identity, so opening another page does not restart it.
/// No `default:` case: a new `Page` must stop this compiling until its view exists.
struct DetailPane: View {
    @Environment(Selection.self) private var selection
    @Environment(AccessibilityPermission.self) private var permission
    @Environment(Listening.self) private var listening
    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        // The stack's own gap is the whole distance from the strip to a page, whose first box is
        // flush.
        VStack {
            // The same state the menu bar reports, so the permission shows whatever the switch
            // says.
            if listening.state == .permissionMissing {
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
                isMultiTapOn: settingsStore.settings.thresholds.isMultiTapOn)
        case .utility(.tuning):
            TuningPage()
        case .utility(.general):
            GeneralPage()
        }
    }
}
