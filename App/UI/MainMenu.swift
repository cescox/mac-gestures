import AppKit

/// The app's menu bar, shown only while the settings window is up. Key equivalents (⌘W, ⌘M, ⌘C, ⌘V)
/// reach their target only if a menu offers them; without one a text field cannot copy. An
/// accessory app draws no menu bar until the activation policy is raised.
@MainActor
enum MainMenu {
    static func install() {
        let bar = NSMenu()
        bar.addItem(app())
        bar.addItem(window())
        NSApp.mainMenu = bar
    }

    /// The first menu is the one macOS titles with the app's name and draws in bold. Every title
    /// reads the name from the bundle, and a sentence carries it as the catalog's `%@`, so a rename
    /// is one build setting.
    private static func app() -> NSMenuItem {
        submenu(titled: Bundle.main.name) { menu in
            menu.addItem(
                withTitle: String(
                    localized: "About \(Bundle.main.name)",
                    comment: "App menu item that opens the standard About panel. the app's name is the app's name. %@ is the app's name."
                ),
                action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                keyEquivalent: ""
            )
            menu.addItem(.separator())
            menu.addItem(
                withTitle: String(
                    localized: "Quit \(Bundle.main.name)",
                    comment: "App menu item that quits the app. the app's name is the app's name. %@ is the app's name."
                ),
                action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            )
        }
    }

    private static func window() -> NSMenuItem {
        submenu(titled: String(localized: "Window", comment: "Title of the menu bar's Window menu.")) { menu in
            menu.addItem(
                withTitle: String(
                    localized: "Close",
                    comment: "Window menu item that closes the settings window (⌘W)."
                ),
                action: #selector(NSWindow.performClose(_:)),
                keyEquivalent: "w"
            )
            menu.addItem(
                withTitle: String(
                    localized: "Minimize",
                    comment: "Window menu item that minimizes the settings window (⌘M)."
                ),
                action: #selector(NSWindow.performMiniaturize(_:)),
                keyEquivalent: "m"
            )
        }
    }

    /// A top-level item and the menu hanging off it, which AppKit needs as two objects.
    private static func submenu(titled title: String, _ fill: (NSMenu) -> Void) -> NSMenuItem {
        let menu = NSMenu(title: title)
        fill(menu)

        let item = NSMenuItem()
        item.submenu = menu
        return item
    }
}
