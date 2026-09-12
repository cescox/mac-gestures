import AppKit

/// What the menu bar shows for the app: the picture, and the words behind it for anybody who cannot
/// see it.
/// Both read `situation`, so they stay in step and are testable with no status bar.
@MainActor
enum StatusIcon {
    enum Situation {
        case watching
        case switchedOff
        case denied
    }

    /// What the icon says. The permission outranks the switch: an app macOS is not allowing cannot
    /// be fixed from here, and is worth the one mark.
    static func situation(isOn: Bool, isTrusted: Bool) -> Situation {
        guard isTrusted else { return .denied }
        return isOn ? .watching : .switchedOff
    }

    /// How faint the icon is drawn when the app is not watching.
    private static let faded: CGFloat = 0.40

    /// The icon's size in points, wider than it is tall as a trackpad is. Stated here so everything
    /// below can be a fraction of it.
    private static let size = NSSize(width: 18, height: 14)

    /// How thick the trackpad is outlined, how round its corners are, and how far the hand keeps
    /// inside it. Points, not fractions: there is one size.
    private static let outline: CGFloat = 1
    private static let corner: CGFloat = 3
    private static let handInset: CGFloat = 1

    /// How far apart the outermost fingertips sit, as a fraction of the width inside the outline,
    /// and how wide a fingertip's dot is, in points. The icon's own, not the pad's or the
    /// sidebar's: a mark that reads at one size need not read at another.
    private static let handSpan: CGFloat = 2.0 / 3
    private static let dot: CGFloat = 4

    /// How much of the fingertips' ink the outline is drawn with: the frame is context, not
    /// subject.
    /// It compounds with `faded`, so a switched-off icon draws its frame fainter than either alone.
    private static let outlineInk: CGFloat = 0.40

    /// How many fingertips the icon draws: three whatever the user has bound, as the app icon does.
    private static let fingers = 3

    /// How much of the icon's height the badge takes, and how far the cleared ring around it
    /// reaches past its edge.
    /// As large as the trackpad's top edge allows: a ring reaching the top border would break it.
    private static let badgeScale: CGFloat = 0.80
    private static let badgeClearance: CGFloat = 1.25

    /// How far the slash keeps inside the icon, how wide it is drawn, and how wide the channel
    /// cleared under it is. Fractions of the icon, so they hold at any size.
    private static let slashInset: CGFloat = 0.10
    private static let slashWidth: CGFloat = 0.09
    private static let slashClearance: CGFloat = 0.18

    /// Three fingertips on a trackpad, faded when the app is not watching, under the mark that says
    /// why.
    /// The outline is what makes it a trackpad rather than an ellipsis.
    /// Drawn at one size whatever it says, so it never grows as its mark appears. A template image.
    static func image(for situation: Situation) -> NSImage {
        let image = NSImage(size: Self.size, flipped: false) { rect in
            let ink = situation == .watching ? 1 : Self.faded
            Self.trackpad(in: rect, ink: ink * Self.outlineInk)
            Self.fingertips(ink: ink)
            switch situation {
            case .watching: break
            case .switchedOff: Self.slash(in: rect)
            case .denied: Self.badge(in: rect)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The trackpad the fingertips land on: outlined, not filled. Stroked inside the bounds, as a
    /// stroke straddles its path and half would fall off the image.
    private static func trackpad(in rect: NSRect, ink: CGFloat) {
        NSColor.black.withAlphaComponent(ink).set()
        let path = NSBezierPath(
            roundedRect: rect.insetBy(dx: Self.outline / 2, dy: Self.outline / 2),
            xRadius: Self.corner, yRadius: Self.corner)
        path.lineWidth = Self.outline
        path.stroke()
    }

    /// The hand, centred in the space the outline leaves, on the display's pixel grid.
    private static func fingertips(ink: CGFloat) {
        // The handler runs once per rasterisation, under a transform scaled to pixels per point.
        let dots = Self.dots(at: NSGraphicsContext.current?.cgContext.ctm.a ?? 1)
        NSColor.black.withAlphaComponent(ink).set()
        for centre in dots.centres {
            NSBezierPath(ovalIn: NSRect(
                x: centre.x - dots.width / 2, y: centre.y - dots.width / 2,
                width: dots.width, height: dots.width)).fill()
        }
    }

    /// Where each fingertip is centred and how wide a dot is, in points, for a display of this
    /// scale: centres on pixel corners and an even pixel width, so edges are whole pixels. Rounded
    /// as offsets from the middle, not as positions: rounding each outer fingertip alone can send
    /// the two sides of a symmetric hand different ways.
    static func dots(at scale: CGFloat) -> (centres: [NSPoint], width: CGFloat) {
        let inside = NSRect(origin: .zero, size: Self.size).insetBy(
            dx: Self.outline + Self.handInset, dy: Self.outline + Self.handInset)
        let hand = HandDiagram.fingertips(of: Self.fingers, spacing: 1, thumbDrop: 0)
        // The diagram is centred on its own extent, so twice the outermost fingertip is its width.
        let span = 2 * (hand.map { abs($0.dx) }.max() ?? 0)
        let spacing = inside.width * Self.handSpan / span

        // Everything below is in pixels until the last line.
        let middle = NSPoint(x: (inside.midX * scale).rounded(), y: (inside.midY * scale).rounded())
        let width = 2 * (Self.dot * scale / 2).rounded()
        // Outward across, to the nearest along: a shade wider rather than closer, or three touches
        // read as a cluster.
        let centres = hand.map { tip in
            NSPoint(x: (middle.x + (tip.dx * spacing * scale).rounded(.awayFromZero)) / scale,
                    y: (middle.y + (tip.dy * spacing * scale).rounded()) / scale)
        }
        return (centres, width / scale)
    }

    /// What the icon says to somebody who cannot see it: the name while the app is working, the
    /// name and the trouble while it is not.
    /// It takes the switch and the permission, not a `Situation`: the mark says only that something
    /// is wrong, the words say which.
    static func spoken(isOn: Bool, isTrusted: Bool) -> String {
        // The name alone: a string that is only the name has nothing to translate.
        let name = Bundle.main.name
        let trouble: String? =
            switch situation(isOn: isOn, isTrusted: isTrusted) {
            case .watching: nil
            case .switchedOff: StatusMenuHeader.switchedOff
            case .denied: AccessibilityPermission.trouble
            }
        guard let trouble else { return name }
        return String(
            localized: "\(name), \(trouble)",
            comment: """
                The menu bar icon's spoken description while something is wrong: the app's name, \
                then what is wrong. Never drawn — it is what the mark on the icon says to somebody \
                who cannot see it.
                """
        )
    }

    /// Clears a channel through what is already drawn, then draws the mark into it. Mandatory: laid
    /// straight over the drawing, a mark merges into it at menu bar size.
    private static func clearing(_ channel: () -> Void, then mark: () -> Void) {
        NSColor.black.set()
        NSGraphicsContext.current?.compositingOperation = .destinationOut
        channel()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        mark()
    }

    /// SF Symbols' own exclamation in a filled circle, at the bottom right over a cleared ring.
    private static func badge(in rect: NSRect) {
        let side = rect.height * Self.badgeScale
        let badge = NSRect(x: rect.maxX - side, y: rect.minY, width: side, height: side)
        Self.clearing {
            NSBezierPath(ovalIn: badge.insetBy(dx: -Self.badgeClearance, dy: -Self.badgeClearance))
                .fill()
        } then: {
            NSImage(systemSymbolName: "exclamationmark.circle.fill", accessibilityDescription: nil)!
                .draw(in: badge)
        }
    }

    /// A stroke from the top-left corner to the bottom-right one, as macOS draws its own: the other
    /// way reads as a different kind of mark rather than as off.
    private static func slash(in rect: NSRect) {
        let path = NSBezierPath()
        path.move(to: NSPoint(
            x: rect.minX + rect.width * Self.slashInset,
            y: rect.maxY - rect.height * Self.slashInset))
        path.line(to: NSPoint(
            x: rect.maxX - rect.width * Self.slashInset,
            y: rect.minY + rect.height * Self.slashInset))
        path.lineCapStyle = .round
        Self.clearing {
            path.lineWidth = rect.height * Self.slashClearance
            path.stroke()
        } then: {
            path.lineWidth = rect.height * Self.slashWidth
            path.stroke()
        }
    }
}
