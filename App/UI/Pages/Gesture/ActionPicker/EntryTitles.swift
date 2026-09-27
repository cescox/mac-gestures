import AppKit

/// The titles an entry is drawn with: closed on the control, open in its list.
@MainActor extension ActionPicker.Entry {
    private static let nameFont = NSFont.menuFont(ofSize: 0)
    private static let keycapFont = NSFont.menuFont(ofSize: NSFont.systemFontSize(for: .small))

    /// No tab stop: in a control sized to its content it collapses to the default interval, so the
    /// gap would step with the name's length. The keycap is centred on the line, as a pop-up
    /// centres its title by height, or the name would drop as the list opens.
    func label(capped: Bool = false, under appearance: NSAppearance) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [.font: Self.nameFont]
        // Only where there is a ceiling: AppKit draws the ellipsis once the cell is narrower than
        // its title.
        if capped {
            let truncating = NSMutableParagraphStyle()
            truncating.lineBreakMode = .byTruncatingTail
            attributes[.paragraphStyle] = truncating
        }
        let text = NSMutableAttributedString(
            string: keycap == nil ? name : "\(name)   ",
            attributes: attributes)
        if let keycap {
            Self.append(Self.keycapImage(keycap, ink: .labelColor, under: appearance), to: text,
                        centredOn: (Self.nameFont.ascender + Self.nameFont.descender) / 2)
        }
        return text
    }

    /// The name carries no colour, so AppKit whitens it on the hovered row; the keycap is a bitmap,
    /// so it is drawn for the row it goes onto.
    func menuTitle(column: NSParagraphStyle, highlighted: Bool,
                   under appearance: NSAppearance) -> NSAttributedString {
        let text = NSMutableAttributedString(string: "\(name)\t", attributes: [.font: Self.nameFont])
        if let keycap {
            let ink: NSColor = highlighted ? .selectedMenuItemTextColor
                : isEnabled ? .labelColor : .disabledControlTextColor
            Self.append(Self.keycapImage(keycap, ink: ink, lit: highlighted, under: appearance), to: text,
                        centredOn: Self.nameFont.capHeight / 2)
        }
        text.addAttribute(.paragraphStyle, value: column, range: NSRange(location: 0, length: text.length))
        return text
    }

    static func column(for groups: [ActionPicker.Group]) -> NSParagraphStyle {
        let column = NSMutableParagraphStyle()
        column.tabStops = [NSTextTab(textAlignment: .right, location: columnStop(for: groups), options: [:])]
        return column
    }

    /// The column is where a keycap ends, so it must fit the entry with the longest name and keycap
    /// together.
    static func columnStop(for groups: [ActionPicker.Group]) -> CGFloat {
        let widest = groups.flatMap(\.entries).map { entry in
            let name = (entry.name as NSString).size(withAttributes: [.font: nameFont]).width
            return name + (entry.keycap.map(keycapWidth) ?? 0)
        }.max() ?? 0
        return widest + gap
    }

    static func keycapWidth(for keycap: String) -> CGFloat {
        ceil((keycap as NSString).size(withAttributes: [.font: keycapFont]).width) + keycapInset.width * 2
    }

    /// The space macOS leaves between a name and its key equivalent, which keycaps stand in for.
    static let gap: CGFloat = 30

    private static let keycapInset = NSSize(width: 6, height: 2)

    /// The ink is the colour the surrounding text will be, and is resolved here under `appearance`:
    /// drawing happens inside a Core Animation commit, where the current appearance is whatever the
    /// thread last had. The tile is faded ink on a plain row, a darker highlight on a lit one,
    /// since faded white would lift toward the glyph.
    private static func keycapImage(_ keycap: String, ink: NSColor, lit: Bool = false,
                                    under appearance: NSAppearance) -> NSImage {
        var ink = ink
        appearance.performAsCurrentDrawingAppearance { ink = ink.usingColorSpace(.sRGB) ?? ink }
        let tile = lit ? NSColor.black.withAlphaComponent(0.15) : ink.withAlphaComponent(0.18)
        let attributes: [NSAttributedString.Key: Any] = [.font: keycapFont, .foregroundColor: ink]
        let inset = keycapInset
        let textSize = (keycap as NSString).size(withAttributes: attributes)
        let size = NSSize(width: keycapWidth(for: keycap),
                          height: ceil(textSize.height) + inset.height * 2)
        return NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).setClip()
            tile.setFill()
            rect.fill()
            (keycap as NSString).draw(at: NSPoint(x: inset.width, y: inset.height), withAttributes: attributes)
            return true
        }
    }

    /// An attachment sits on the baseline by default, which reads too low.
    private static func append(_ image: NSImage, to text: NSMutableAttributedString,
                               centredOn centre: CGFloat) {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = NSRect(x: 0, y: centre - image.size.height / 2,
                                   width: image.size.width, height: image.size.height)
        text.append(NSAttributedString(attachment: attachment))
    }
}
