import AppKit
import SwiftUI
import Testing

@MainActor @Suite struct DetailPaneTests {
    /// General pins nothing, so its form takes back its own top margin, which would draw over the
    /// strip's lower half. Read off the pixels: the tint runs as far down as the strip is tall.
    @Test(arguments: [Page.utility(.general), .gesture(fingers: 3)])
    func thePermissionStripIsDrawnWhole(on page: Page) async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let selection = Selection()
        selection.page = page
        let pane = NSHostingView(rootView: DetailPane().environment(selection).environment(app.assembly))
        pane.frame = NSRect(x: 0, y: 0, width: 508, height: 600)
        pane.appearance = NSAppearance(named: .aqua)
        try await Task.sleep(for: .milliseconds(50))
        pane.layoutSubtreeIfNeeded()
        #expect(app.listening.state == .permissionMissing)

        let strip = NSHostingView(rootView: StatusBanner(kind: .permissionMissing).environment(app.assembly))
        let bitmap = try #require(pane.bitmapImageRepForCachingDisplay(in: pane.bounds))
        pane.cacheDisplay(in: pane.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsHigh) / pane.bounds.height

        #expect(CGFloat(Self.tintedRows(in: bitmap)) >= (strip.fittingSize.height - 1) * scale)
    }

    /// Rows from the top, down the left edge, where the strip's yellow shows: more red than blue.
    private static func tintedRows(in bitmap: NSBitmapImageRep) -> Int {
        var rows = 0
        while rows < bitmap.pixelsHigh,
            let colour = bitmap.colorAt(x: 2, y: rows)?.usingColorSpace(.sRGB),
            colour.redComponent - colour.blueComponent > 0.04
        {
            rows += 1
        }
        return rows
    }
}
