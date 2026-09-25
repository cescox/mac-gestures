import AppKit
import Testing

/// When the tiling macOS remembers beside the frame is dropped. A tiled window is put back into its
/// tile on every open, so a frame that no longer matches the tile is the one sign of a resize.
@MainActor @Suite struct WindowFrameTests {
    private let key = WindowFrame.key

    @Test func tilingIsDroppedOnceTheWindowHasBeenResizedOutOfIt() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set("386 230 723 708 0 0 1496 938 \(tiling)", forKey: key)

        WindowFrame.forgetStaleTiling(in: suite.defaults)

        #expect(suite.defaults.string(forKey: key) == "386 230 723 708 0 0 1496 938")
    }

    @Test func tilingNobodyHasResizedIsLeftStanding() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let filled = "386 0 723 938 0 0 1496 938 \(tiling)"
        suite.defaults.set(filled, forKey: key)

        WindowFrame.forgetStaleTiling(in: suite.defaults)

        #expect(suite.defaults.string(forKey: key) == filled)
    }

    @Test func aFrameWithNoTilingIsLeftAlone() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set("386 230 723 708 0 0 1496 938", forKey: key)

        WindowFrame.forgetStaleTiling(in: suite.defaults)

        #expect(suite.defaults.string(forKey: key) == "386 230 723 708 0 0 1496 938")
    }

    /// The empty string is what a debug launch maps every stored key to (`CleanLaunch`).
    @Test func anythingThatIsNotAFrameIsLeftAlone() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        WindowFrame.forgetStaleTiling(in: suite.defaults)
        #expect(suite.defaults.string(forKey: key) == nil)

        for value in ["", "not a frame at all", "386 230 723 \(tiling)"] {
            suite.defaults.set(value, forKey: key)
            WindowFrame.forgetStaleTiling(in: suite.defaults)
            #expect(suite.defaults.string(forKey: key) == value)
        }
    }

    private let tiling = """
        {"tilingState":{"tilingPosition":9,"normalizedSize":1,\
        "untiledFrame":"{{411, 29}, {723, 711}}"}}
        """
}
