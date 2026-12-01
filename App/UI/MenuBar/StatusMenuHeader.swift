import AppKit

/// The status menu's first row: the app's name, what it is doing, and its on/off switch. In a
/// release build it is the only place either is said.
///
/// A menu item carrying a view draws nothing an ordinary item does, so the font, colours and
/// layout are stated here. No highlight, deliberately: the row is not a command. Its controls
/// draw in the accent colour through `viewWillMove(toWindow:)`, done to the window, so a second
/// control needs nothing of its own.
@MainActor
final class StatusMenuHeader: NSView {
    /// Found against a drawn menu: AppKit publishes no inset for a menu item's title.
    /// `StatusMenuHeaderTests` fails when a macOS moves the titles.
    private enum Metrics {
        /// Puts the name on the edge of the title of every item macOS draws without an icon. macOS
        /// 26 and 27 set those titles further in than earlier releases, so the row follows each.
        static var leading: CGFloat {
            if #available(macOS 27, *) { 16 } else if #available(macOS 26, *) { 38 } else { 14 }
        }
        static let trailing: CGFloat = 17
        static let top: CGFloat = 7
        static let bottom: CGFloat = 9
        static let lineGap: CGFloat = 1
        static let gutter: CGFloat = 16
        /// Wide enough that the menu opens at a deliberate width; the row stretches with a wider
        /// menu.
        static let minimumWidth: CGFloat = 232
    }

    // Not through the string catalog: a string that is only the name has nothing to translate.
    private let name = NSTextField(labelWithString: Bundle.main.name)
    private let stateLine = NSTextField(labelWithString: "")
    private let control: OnOffSwitch

    private let listening: Listening

    /// The identifier on the switch, spelled here and again in `AppTests/UI`, which links against
    /// nothing in the bundle.
    static let switchIdentifier = "onOff"

    init(listening: Listening, settingsStore: SettingsStore) {
        self.listening = listening
        control = OnOffSwitch(listening: listening, settingsStore: settingsStore)
        super.init(frame: .zero)

        // The menu's own font, at size 0: AppKit's "whatever the menu is drawn at".
        name.font = NSFont.menuFont(ofSize: 0)
        stateLine.font = NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
        stateLine.textColor = .secondaryLabelColor

        control.controlSize = .regular
        // A menu makes the first control its key view; a focus ring on open reads as demanding
        // attention.
        control.refusesFirstResponder = true
        control.focusRingType = .none
        control.setAccessibilityIdentifier(Self.switchIdentifier)

        for view in [name, stateLine, control] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }

        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Metrics.leading),
            name.topAnchor.constraint(equalTo: topAnchor, constant: Metrics.top),
            stateLine.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            stateLine.topAnchor.constraint(equalTo: name.bottomAnchor, constant: Metrics.lineGap),
            stateLine.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Metrics.bottom),

            control.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Metrics.trailing),
            control.centerYAnchor.constraint(equalTo: centerYAnchor),
            // Greater-than, so a long state line pushes the row wider instead of sliding under the
            // switch.
            control.leadingAnchor.constraint(
                greaterThanOrEqualTo: name.trailingAnchor, constant: Metrics.gutter),
            control.leadingAnchor.constraint(
                greaterThanOrEqualTo: stateLine.trailingAnchor, constant: Metrics.gutter),

            widthAnchor.constraint(greaterThanOrEqualToConstant: Metrics.minimumWidth),
        ])

        // Mandatory: a menu sizes an item from its view's frame, and a view laid out only by
        // constraints has none, so the row is drawn a point tall and cannot be clicked.
        frame = NSRect(origin: .zero, size: fittingSize)
        // The menu is as wide as its longest item, which moves with what it says.
        autoresizingMask = [.width]

        // For as long as the row exists: the menu stays open when its switch is used.
        onEveryChange(self) { header in
            header.stateLine.stringValue = header.listening.state.name
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// Tells the menu's window it has become key, which draws the switch in the accent colour.
    /// AppKit draws a control unemphasized until its window is key, and a menu's window never
    /// becomes key: `becomeKey()` sent directly puts every control in the menu in the emphasized
    /// state. Activating the app instead would take the keyboard from whatever the person was
    /// using.
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        newWindow?.becomeKey()
    }
}
