import SwiftUI

/// The app's entry point. The first statement answers for a child process and never returns: the
/// permission is put to a child of the app, and one that reached the scene would put a second item
/// in the menu bar. `App.init()` is the earliest hook, before any scene exists.
@main
struct MainApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        InputMonitoringChild.answerIfAsked()
    }

    /// A scene that shows nothing: a SwiftUI `App` must declare one, and the menu bar is AppKit's.
    /// Qualified, because `Settings` is also this app's own type.
    var body: some Scene {
        SwiftUI.Settings { EmptyView() }
    }
}
