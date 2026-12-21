import AppKit

extension NSBitmapImageRep {
    @MainActor static func drawn(size: CGSize, _ draw: () -> Void) -> NSBitmapImageRep {
        let pixels = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        return pixels
    }
}
