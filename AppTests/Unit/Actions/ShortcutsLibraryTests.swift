import Foundation
import Testing

@Suite struct ShortcutsLibraryTests {
    @Test func aReadThatWorksAnswersTheNames() {
        let names = ShortcutsLibrary.names(from: "/usr/bin/printf", arguments: ["Crop\n\nResize Image\n"], timeout: 5)
        #expect(names == ["Crop", "Resize Image"])
    }

    /// Told apart, so a failure never greys *Run Shortcut…* or calls every bound Shortcut missing.
    @Test func aFailedReadIsNotAnEmptyLibrary() {
        #expect(ShortcutsLibrary.names(from: "/usr/bin/printf", arguments: [""], timeout: 5) == [])
        #expect(ShortcutsLibrary.names(from: "/usr/bin/false", arguments: [], timeout: 5) == nil)
        #expect(ShortcutsLibrary.names(from: "/nonexistent/shortcuts", arguments: [], timeout: 5) == nil)
    }

    @Test func aReadThatHangsGivesUp() {
        let started = Date()
        #expect(ShortcutsLibrary.names(from: "/bin/sleep", arguments: ["10"], timeout: 0.3) == nil)
        #expect(Date().timeIntervalSince(started) < 5)
    }
}
