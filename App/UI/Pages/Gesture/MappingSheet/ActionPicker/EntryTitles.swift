import AppKit

/// The titles an entry is drawn with: closed on the control, open in its list.
@MainActor extension ActionPicker.Entry {
    private static let nameFont = NSFont.menuFont(ofSize: 0)

    /// No tab stop: in a control sized to its content it collapses to the default interval, so the
    /// gap would step with the name's length. The keycap is centred on the line, as a pop-up
    /// centres its title by height, or the name would drop as the list opens.
    func label(capped: Bool = false, under appearance: NSAppearance) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [.font: Self.nameFont]
        // Only where there is a ceiling: AppKit draws the ellipsis once the cell is narrower than
        // its title.
        if capped {
            let truncating = NSMutableParagraphStyle()
            truncating.lineBreakMode = .byTruncatingMiddle
            attributes[.paragraphStyle] = truncating
        }
        let text = NSMutableAttributedString()
        if let icon, let image = Self.iconImage(icon, ink: .labelColor, under: appearance) {
            Self.append(image, to: text, centredOn: (Self.nameFont.ascender + Self.nameFont.descender) / 2)
            // A spacer of the row's gap: a space differs per font, and `kern` is not applied to an
            // image.
            Self.appendSpacer(to: text)
        }
        text.append(NSAttributedString(string: name, attributes: attributes))
        if let keycap {
            Self.appendSpacer(to: text)
            Self.append(Keycap.image(keycap, ink: .labelColor, under: appearance), to: text,
                        centredOn: (Self.nameFont.ascender + Self.nameFont.descender) / 2)
        }
        // The rule of a paragraph is its first character's, and a leading image has none.
        if let style = attributes[.paragraphStyle] {
            text.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: text.length))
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
            Self.append(Keycap.image(keycap, ink: ink, lit: highlighted, under: appearance), to: text,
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
            return name + (entry.keycap.map(Keycap.width(for:)) ?? 0)
        }.max() ?? 0
        return widest + gap
    }

    /// The space macOS leaves between a name and its key equivalent, which keycaps stand in for.
    static let gap: CGFloat = 30

    private static func iconImage(_ icon: ActionLabel.Icon, ink: NSColor,
                                  under appearance: NSAppearance) -> NSImage? {
        var ink = ink
        appearance.performAsCurrentDrawingAppearance { ink = ink.usingColorSpace(.sRGB) ?? ink }
        return icon.image(size: ActionLabel.iconSize, ink: ink)
    }

    /// Transparent: an attachment with no picture has no width.
    private static func appendSpacer(to text: NSMutableAttributedString) {
        let spacer = NSTextAttachment()
        spacer.image = NSImage(size: NSSize(width: ActionLabel.faceGap, height: 1))
        spacer.bounds = NSRect(x: 0, y: 0, width: ActionLabel.faceGap, height: 1)
        text.append(NSAttributedString(attachment: spacer))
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
