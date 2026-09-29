import AppKit
import SwiftUI
import Testing

@MainActor
@Suite struct KeycapTests {
    @Test(arguments: ["⌘C", "↩", "⌃", "fn⌥⌘←"])
    func theRowsKeycapAndThePopUpsAreOneSize(keys: String) {
        let drawn = NSHostingView(rootView: Keycap(keys: keys)).fittingSize
        let bitmap = Keycap.image(keys, ink: .labelColor, under: NSAppearance(named: .aqua)!).size

        #expect(drawn.height == bitmap.height)
        #expect(abs(drawn.width - bitmap.width) <= 1, "SwiftUI measures text to fractions the bitmap rounds up")
    }
}
