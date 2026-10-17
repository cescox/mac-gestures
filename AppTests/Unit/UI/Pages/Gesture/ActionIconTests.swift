import AppKit
import Testing

@MainActor
@Suite struct ActionIconTests {
    /// A template would be drawn in the text's ink and lose the yellow.
    @Test func theWarningIsDrawnInItsOwnColours() throws {
        let image = try #require(ActionIcon.warning.image(size: 16, ink: .labelColor))
        let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        var yellow = false
        for x in 0..<bitmap.pixelsWide { for y in 0..<bitmap.pixelsHigh {
            if let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.5,
               c.redComponent > 0.7, c.greenComponent > 0.5, c.blueComponent < 0.4 { yellow = true }
        } }
        #expect(yellow)
    }
}
