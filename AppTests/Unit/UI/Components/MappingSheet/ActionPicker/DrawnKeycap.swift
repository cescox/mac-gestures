import AppKit

@MainActor
extension NSAttributedString {
    /// Drawn under a chosen appearance, because the one AppKit would use is not under a test's
    /// control.
    func keycapBitmap(drawnUnder appearance: NSAppearance = PickerFixture.aqua,
                      over ground: NSColor? = nil) -> NSBitmapImageRep? {
        guard let image = keycapImage else { return nil }
        return .drawn(size: image.size) {
            appearance.performAsCurrentDrawingAppearance {
                if let ground {
                    ground.setFill()
                    NSRect(origin: .zero, size: image.size).fill()
                }
                image.draw(in: NSRect(origin: .zero, size: image.size))
            }
        }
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
