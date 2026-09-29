import AppKit

@MainActor
extension NSAttributedString {
    /// Drawn under a chosen appearance, because the one AppKit would use is not under a test's
    /// control.
    func keycapBitmap(drawnUnder appearance: NSAppearance = PickerFixture.aqua,
                      over ground: NSColor? = nil) -> NSBitmapImageRep? {
        guard let image = keycapImage else { return nil }
        let pixels = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(image.size.width), pixelsHigh: Int(image.size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
        appearance.performAsCurrentDrawingAppearance {
            if let ground {
                ground.setFill()
                NSRect(origin: .zero, size: image.size).fill()
            }
            image.draw(in: NSRect(origin: .zero, size: image.size))
        }
        NSGraphicsContext.restoreGraphicsState()
        return pixels
    }

    func keycapPixels(drawnUnder appearance: NSAppearance = PickerFixture.aqua) -> Data? {
        keycapBitmap(drawnUnder: appearance)?.tiffRepresentation
    }

    var keycapImage: NSImage? {
        var image: NSImage?
        enumerateAttribute(.attachment, in: NSRange(location: 0, length: length)) { value, _, _ in
            if let attachment = value as? NSTextAttachment, let picture = attachment.image, picture.size.height > 1 {
                image = picture
            }
        }
        return image
    }
}
