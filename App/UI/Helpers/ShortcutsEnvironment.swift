import SwiftUI

extension EnvironmentValues {
    /// The person's Shortcuts by name, or nil while unread or unreadable. Nil is the default so a
    /// control nobody set it for reads as not knowing, not as an empty library.
    @Entry var shortcuts: [String]?
}

extension View {
    /// Reads the person's Shortcuts as the view appears, or nil where unreadable. Off the main
    /// actor: a child process reads the library, inheriting the sandbox with no entitlement or
    /// prompt.
    func readingShortcuts(into shortcuts: Binding<[String]?>) -> some View {
        task { shortcuts.wrappedValue = await Task.detached { ShortcutsLibrary.names() }.value }
    }
}
