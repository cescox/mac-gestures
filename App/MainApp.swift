import SwiftUI

/// The app's entry point.
@main
struct MainApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    /// A scene that shows nothing: a SwiftUI `App` must declare one, and the app's place is the
    /// `NSStatusItem` that `Assembly.start()` puts up. The standard menus stay, since SwiftUI
    /// rebuilds the menu bar whenever its scenes change and would lose one installed over it; Edit
    /// is needed for ⌘C and ⌘V in the address field. Its Settings item is removed, as the window it
    /// would open is the one already up. Qualified, because `Settings` is also this app's own type.
    var body: some Scene {
        SwiftUI.Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appInfo) {
                    Button(Self.about) {
                        // The build number is the version, which the panel would otherwise print
                        // twice.
                        NSApp.orderFrontStandardAboutPanel(options: [.version: ""])
                    }
                }
                CommandGroup(replacing: .appSettings) {}
            }
    }

    private static var about: String {
        String(
            localized: "About \(Bundle.main.name)",
            comment: """
                App menu item, there while the window is open, that opens macOS's standard About \
                window with the app's icon, name and version. %@ is the app's name.
                """)
    }
}
