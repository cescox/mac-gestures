import AppKit

/// The toolbar item's view for the on/off switch: the switch, and the gap that keeps it off the
/// window's edge. The toolbar loses the size signal inside its own layout, so `settle()` is called
/// before the window first shows.
final class SwitchItem: NSView {
    let `switch` = NSSwitch()
    private var intrinsic: NSSize

    var isOn: Bool {
        get { `switch`.state == .on }
        set { `switch`.state = newValue ? .on : .off }
    }

    init() {
        `switch`.controlSize = .large
        // The name alone: a string that is only the name has nothing to translate.
        `switch`.setAccessibilityLabel(Bundle.main.name)
        // What the switch says for now, so there is a layout to read from; corrected in `layout`.
        intrinsic = `switch`.fittingSize
        super.init(frame: .zero)
        // A group, so a screen reader reaches the switch: a toolbar item stands in for a button
        // view and wraps anything else.
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        addSubview(`switch`)
        `switch`.translatesAutoresizingMaskIntoConstraints = false
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            `switch`.leadingAnchor.constraint(equalTo: leadingAnchor),
            `switch`.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override var intrinsicContentSize: NSSize { intrinsic }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        `switch`.invalidateIntrinsicContentSize()
    }

    /// Lays the window out so the switch's place is read, then hands the toolbar the size that
    /// reading asked for, and lays it out again to take it.
    func settle() {
        window?.layoutIfNeeded()
        invalidateIntrinsicContentSize()
        window?.layoutIfNeeded()
    }

    /// Reads where the toolbar put the switch and sizes this view to match, on every pass: the
    /// toolbar places this after it, so a stale read is followed by a right one.
    override func layout() {
        super.layout()
        guard let window else { return }
        let placed = `switch`.convert(`switch`.bounds, to: nil)
        let gapAbove = window.frame.height - placed.maxY
        let gapBeside = window.frame.width - convert(bounds, to: nil).maxX
        let wanted = NSSize(width: placed.width + gapAbove - gapBeside, height: placed.height)
        guard wanted != intrinsic else { return }
        intrinsic = wanted
        invalidateIntrinsicContentSize()
    }
}
