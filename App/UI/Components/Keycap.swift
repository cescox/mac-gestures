import AppKit
import SwiftUI

/// Keys drawn as a keycap. SwiftUI on a row, a bitmap for a menu item's title (which can carry
/// only an image); both read their look from here.
struct Keycap: View {
    let keys: String

    var body: some View {
        Text(keys)
            .font(Font(Self.font))
            .padding(.horizontal, Self.inset.width)
            // On the bitmap's baseline.
            .padding(.bottom, Self.inset.height)
            .frame(height: Self.height, alignment: .bottom)
            .background(RoundedRectangle(cornerRadius: Self.corner).fill(.foreground.opacity(Self.fade)))
    }

    /// The ink is given, because AppKit will not recolour a bitmap, and resolved under
    /// `appearance`, never at draw time, when the current appearance may be another's. A lit row's
    /// tile is shaded darker, since faded white on the highlight nearly meets the glyph.
    static func image(_ keys: String, ink: NSColor, lit: Bool = false,
                      under appearance: NSAppearance) -> NSImage {
        var ink = ink
        appearance.performAsCurrentDrawingAppearance { ink = ink.usingColorSpace(.sRGB) ?? ink }
        let tile = lit ? NSColor.black.withAlphaComponent(0.15) : ink.withAlphaComponent(fade)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
        let size = NSSize(width: width(for: keys), height: height)
        return NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner).setClip()
            tile.setFill()
            rect.fill()
            (keys as NSString).draw(at: NSPoint(x: inset.width, y: inset.height), withAttributes: attributes)
            return true
        }
    }

    static func width(for keys: String) -> CGFloat {
        ceil((keys as NSString).size(withAttributes: [.font: font]).width) + inset.width * 2
    }

    static let font = NSFont.menuFont(ofSize: NSFont.systemFontSize(for: .small))

    static let height = ceil(("Aa" as NSString).size(withAttributes: [.font: font]).height) + inset.height * 2

    private static let inset = NSSize(width: 6, height: 2)
    private static let corner: CGFloat = 4
    private static let fade: CGFloat = 0.18
}
