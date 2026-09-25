import Foundation
import Testing

/// What a test's suite leaves behind on the machine running it: nothing.
@MainActor @Suite struct DefaultsSuiteTests {
    func file(of name: String) -> URL {
        name.hasPrefix("/")
            ? URL(fileURLWithPath: name + ".plist")
            : FileManager.default.homeDirectoryForCurrentUser
                .appending(path: "Library/Preferences/\(name).plist")
    }

    /// Nor any folder for it to reappear in: emptying a domain leaves its file, and a deleted one
    /// is written back, but not into a folder that is gone.
    @Test func removingLeavesNoFile() async {
        let suite = DefaultsSuite.fresh()
        suite.defaults.set(true, forKey: "written")
        let file = file(of: suite.name)
        #expect(await eventually { FileManager.default.fileExists(atPath: file.path) })

        suite.remove()

        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
    }
}
