import AppKit

/// The status menu's first row: the app's name, what it is doing, and its on/off switch. In a
/// release build it is the only place either is said.
///
/// A menu item carrying a view draws nothing an ordinary item does, so the font, colours and
/// layout are stated here. No highlight, deliberately: the row is not a command. Its controls
/// draw in the accent colour through `viewWillMove(toWindow:)`, done to the window, so a second
/// control needs nothing of its own.
@MainActor
final class StatusHeader: NSView {
    /// Found against a drawn menu: AppKit publishes no inset for a menu item's title. `leading`
    /// lines the name up with every icon-less item macOS draws.
    private enum Metrics {
        static let leading: CGFloat = 14
        static let trailing: CGFloat = 17
        static let top: CGFloat = 7
        static let bottom: CGFloat = 9
        static let lineGap: CGFloat = 1
        static let gutter: CGFloat = 16
        /// Wide enough that the menu opens at a deliberate width, not its longest item's.
        static let minimumWidth: CGFloat = 232
    }

    private let name = NSTextField(labelWithString: Bundle.main.name)
    private let stateLine = NSTextField(labelWithString: "")
    /// The system's switch; `viewWillMove(toWindow:)` below is what draws it in the accent colour.
    private let control = NSSwitch()

    private let listening: Listening
    private let inputMonitoring: InputMonitoring
    /// Told when the switch moves. The row never writes `Listening`: `SettingsStore` owns what "on"
    /// means.
    private let whenToggled: @MainActor (Bool) -> Void

    /// The identifier on the switch, spelled here and again in `AppTests/UI`, which links against
    /// nothing in the bundle.
    static let switchIdentifier = "onOff"

    init(
        listening: Listening,
        inputMonitoring: InputMonitoring,
        whenToggled: @escaping @MainActor (Bool) -> Void
    ) {
        self.listening = listening
        self.inputMonitoring = inputMonitoring
        self.whenToggled = whenToggled
        super.init(frame: .zero)

        // The menu's own font, at size 0: AppKit's "whatever the menu is drawn at".
        name.font = NSFont.menuFont(ofSize: 0)
        stateLine.font = NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
        stateLine.textColor = .secondaryLabelColor

        control.controlSize = .regular
        control.target = self
        control.action = #selector(toggle)
        // A menu makes the first control its key view; a focus ring on open reads as demanding
        // attention.
        control.refusesFirstResponder = true
        control.focusRingType = .none
        // The name alone, as the status item's icon carries it; not localised.
        control.setAccessibilityLabel(Bundle.main.name)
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

    /// Reads both sources again and redraws the row, each time the menu opens and whenever the
    /// switch is used.
    func refresh() {
        control.state = listening.isOn ? .on : .off
        stateLine.stringValue = Self.words(
            listening: listening, inputMonitoring: inputMonitoring)
    }

    /// What the row says the app is doing, in four states; a denial writes its own line below.
    /// Switched off is answered first; never allowed before the tap, since a first launch made
    /// none.
    /// The line for an app turned off, shared with `StatusItem`.
    static let switchedOff = String(
        localized: "Off",
        comment: """
            That the app is switched off. Under the app's name at the top of the status-bar menu beside the \
            switch, and spoken after the app's name as the menu bar icon's description. The app is \
            not watching the trackpad because the person turned it off — this is not a fault and \
            nothing offers a remedy.
            """
    )

    static func words(listening: Listening, inputMonitoring: InputMonitoring) -> String {
        guard listening.isOn else { return switchedOff }
        if case .notAllowed = inputMonitoring.denial(whileOn: listening) {
            return String(
                localized: "Not seeing your taps",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, while \
                    macOS has never allowed the app to see taps. The lines directly below say what \
                    that means and offer the remedy, so this one only names the situation.
                    """
            )
        }
        guard listening.isListening else {
            return String(
                localized: "Not started",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, when the app \
                    is switched on and allowed but its trackpad tap did not start. Rare, and \
                    retried every second, so the line usually replaces itself.
                    """
            )
        }
        return String(
            localized: "Watching for taps",
            comment: """
                Under the app's name at the top of the status-bar menu, beside the switch, when the app is \
                on and working. Says what the app is doing rather than that it is "on", which the \
                switch beside it already shows.
                """
        )
    }

    /// The switch moved. Reported outward and read back: `refresh` asks `Listening` what it now
    /// says rather than assuming, and the state line must move while the menu stays open.
    @objc private func toggle(_ sender: NSSwitch) {
        whenToggled(sender.state == .on)
        refresh()
    }
}
