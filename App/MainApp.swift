import SwiftUI

/// The app's entry point. The first statement answers for a child process and never returns: the
/// permission is put to a child of the app, and one that reached the scene would put a second item
/// in the menu bar. `App.init()` is the earliest hook, before any scene exists.
@main
struct MainApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        PermissionChecker.answerIfAsked()
    }

    /// A scene that shows nothing: a SwiftUI `App` must declare one, and the app's place is the
    /// `NSStatusItem` that `Assembly.start()` puts up. The standard menus stay, since SwiftUI
    /// rebuilds the menu bar whenever its scenes change and would lose one installed over it; Edit
    /// is needed for ⌘C and ⌘V in the address field. Its Settings item is removed, as the window it
    /// would open is the one already up. Qualified, because `Settings` is also this app's own type.
    var body: some Scene {
        SwiftUI.Settings { EmptyView() }
            .commands { CommandGroup(replacing: .appSettings) {} }
    }
}
