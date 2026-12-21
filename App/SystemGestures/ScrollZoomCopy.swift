import Foundation

extension SystemGestureCopy {
    /// The sheet behind the ⚠︎ on a Middle Drag row while Zoom's scroll gesture zooms on `keys`.
    init(scrollZoom keys: KeyCombination.Modifiers) {
        title = String(
            localized: "macOS zooms the screen while you hold \(keys.symbols)",
            comment: """
                Heading of the sheet behind the ⚠︎ on a Middle Drag row while Accessibility's Zoom \
                zooms on a scroll with a modifier key held. The value is that key's symbol, such \
                as ⌃: with it held, moving the fingers zooms the screen instead of dragging.
                """)
        message = String(
            localized: "To drag with \(keys.symbols) held:",
            comment: """
                Opens the steps on the sheet behind the ⚠︎ on a Middle Drag row. The value is the \
                modifier key's symbol, such as ⌃. Ends in a colon; the numbered steps follow.
                """)
        steps = [
            Self.open(.zoom),
            AttributedString(
                localized: "Turn off “**\(Self.scrollGesture)**”, or set “**\(Self.scrollGestureKey)**” to a key you do not drag with.",
                comment: """
                    The second step on the sheet behind the ⚠︎ on a Middle Drag row. The values \
                    are the switch and the pop-up in System Settings › Accessibility › Zoom, \
                    named as System Settings spells them. The double asterisks make what is \
                    between them bold — what the person has to find in the pane — and stay in \
                    every translation.
                    """),
        ]
        why = String(
            localized: "macOS takes the fingers' movement before any app sees it, so Middle Drag cannot drag while \(keys.symbols) is down.",
            comment: """
                The explanation on the sheet behind the ⚠︎ on a Middle Drag row: why the app \
                cannot keep dragging with the key held. The value is the key's symbol, such as ⌃.
                """)
        line = nil
        location = .zoom
    }

    private static var scrollGesture: String {
        String(
            localized: "Use scroll gesture with modifier keys to zoom",
            comment: """
                A switch in System Settings › Accessibility › Zoom, named in the sheet behind the \
                ⚠︎ on a Middle Drag row. Must match System Settings in this language: the \
                Accessibility extension's string zoom.useScrollGesture.
                """)
    }

    private static var scrollGestureKey: String {
        String(
            localized: "Modifier key for scroll gesture",
            comment: """
                A pop-up in System Settings › Accessibility › Zoom, named in the sheet behind the \
                ⚠︎ on a Middle Drag row. Must match System Settings in this language: the \
                Accessibility extension's string zoom.scrollGestureSelectModifier.
                """)
    }
}
