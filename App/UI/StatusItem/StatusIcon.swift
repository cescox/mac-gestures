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


    /// What the icon says. The permission outranks the switch: an app somebody turned off can be
    /// turned on, but a denial cannot be fixed from here, and is worth the one mark.
    static func situation(isOn: Bool, isTrusted: Bool) -> Situation {
        guard isTrusted else { return .denied }
        return isOn ? .watching : .switchedOff
    }
    /// How faint the icon is drawn when the app is not watching.
    private static let fadedHand: CGFloat = 0.40

    /// How much of the icon's height the badge takes, and how far the cleared ring around it
    /// reaches past its edge.
    private static let badgeScale: CGFloat = 0.55
    private static let badgeClearance: CGFloat = 1

    /// How far the slash keeps inside the icon, how wide it is drawn, and how wide the channel
    /// cleared under it is. Fractions of the icon, so they hold at any size.
    private static let slashInset: CGFloat = 0.10
    private static let slashWidth: CGFloat = 0.09
    private static let slashClearance: CGFloat = 0.18

    /// The icon: a hand, faded when the app is not watching, under the mark that says why. Only
    /// `watching` is full strength, with no mark.
    /// Drawn at one size whatever it says, so it never grows as its mark appears. A template image:
    /// the bar decides its colour, and the fade survives as alpha.
    static func image(for situation: Situation) -> NSImage {
        let hand = NSImage(systemSymbolName: "hand.tap", accessibilityDescription: nil)!
        let image = NSImage(size: hand.size, flipped: false) { rect in
            hand.draw(
                in: rect, from: .zero, operation: .sourceOver,
                fraction: situation == .watching ? 1 : Self.fadedHand)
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

    /// Clears a channel through what is already drawn, then draws the mark into it.
    /// Mandatory, not decoration: a mark laid over the hand merges into it at menu bar size.
    private static func clearing(_ channel: () -> Void, then mark: () -> Void) {
        NSColor.black.set()
        NSGraphicsContext.current?.compositingOperation = .destinationOut
        channel()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        mark()
    }

    /// SF Symbols' exclamation mark, bottom-right over a cleared circle.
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

    /// A stroke from the bottom-left to the top-right corner. Drawn because SF Symbols has no
    /// slashed `hand.tap`; it runs against Apple's slashes so it crosses the pointing finger
    /// instead of hiding it.
    private static func slash(in rect: NSRect) {
        let path = NSBezierPath()
        path.move(to: NSPoint(
            x: rect.minX + rect.width * Self.slashInset,
            y: rect.minY + rect.height * Self.slashInset))
        path.line(to: NSPoint(
            x: rect.maxX - rect.width * Self.slashInset,
            y: rect.maxY - rect.height * Self.slashInset))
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
