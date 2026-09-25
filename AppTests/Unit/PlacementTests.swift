import Foundation
import Testing

/// The rules for where a file goes that a machine can check: SwiftUI only in the UI tree, no
/// concept folder of one file, and every unit suite at its source's mirrored path.
@Suite struct PlacementTests {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Suites named for what they pin rather than for a source file, so no source mirrors them.
    static let claims: Set = ["PlacementTests.swift"]

    /// Enumerated relative to `folder`: a checkout reached through a symlink lists under the
    /// resolved path, which a cut absolute prefix would not match.
    static func swiftFiles(under folder: String) -> [String] {
        let paths = FileManager.default.enumerator(atPath: root.appending(path: folder).path)?
            .compactMap { $0 as? String } ?? []
        return paths
            .filter { $0.hasSuffix(".swift") }
            .map { folder + "/" + $0 }
            .sorted()
    }

    /// Whether `line` imports SwiftUI or the `SwiftUICore` beneath it, whole or one declaration.
    static func importsSwiftUI(_ line: Substring) -> Bool {
        line.contains(/^\s*(@\w+\s+)*import\s+((typealias|struct|class|enum|protocol|let|var|func)\s+)?SwiftUI(Core)?(\.|\s|$)/)
    }

    @Test func theTreeIsFound() {
        #expect(Self.swiftFiles(under: "App").count > 50)
        #expect(Self.swiftFiles(under: "AppTests/Unit").count > 50)
    }

    /// `MainApp` is the exception: an app's `@main` is a SwiftUI `App`.
    @Test func onlyTheUITreeImportsSwiftUI() throws {
        let outside = Self.swiftFiles(under: "App")
            .filter { !$0.hasPrefix("App/UI/") && $0 != "App/MainApp.swift" }
        let importing = try outside.filter { file in
            try String(contentsOf: Self.root.appending(path: file), encoding: .utf8)
                .split(separator: "\n").contains(where: Self.importsSwiftUI)
        }

        #expect(importing == [])
    }

    @Test func noConceptFolderHoldsOneFile() throws {
        let folders = try FileManager.default.contentsOfDirectory(
            at: Self.root.appending(path: "App"), includingPropertiesForKeys: [.isDirectoryKey])
            .filter { try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true }
        let single = folders
            .map { "App/" + $0.lastPathComponent }
            .filter { Self.swiftFiles(under: $0).count == 1 }

        #expect(single == [])
    }

    /// A fixture's own suite sits with the fixture, and a suite named for a claim has no source.
    @Test func everyUnitSuiteMirrorsItsSource() {
        let unmirrored = Self.swiftFiles(under: "AppTests/Unit")
            .filter { $0.hasSuffix("Tests.swift") && !$0.hasPrefix("AppTests/Unit/Fixtures/") }
            .filter { !Self.claims.contains(($0 as NSString).lastPathComponent) }
            .filter { suite in
                let source = "App/" + suite.dropFirst("AppTests/Unit/".count).dropLast("Tests.swift".count) + ".swift"
                return !FileManager.default.fileExists(atPath: Self.root.appending(path: source).path)
            }

        #expect(unmirrored == [])
    }
}
