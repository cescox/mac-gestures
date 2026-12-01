import AppKit

/// `OnOffSwitch` as the toolbar lays it out: the switch at its leading edge, and to its right
/// the gap that keeps it off the window's edge. The switch should stand as far from the window's
/// edge as from the titlebar's top and bottom; AppKit states neither distance, so both are read
/// off the layout the toolbar has just done. A toolbar takes no signal from a custom view after
/// placing it except an invalidated intrinsic size, and that is lost inside the toolbar's own
/// layout, so the window calls `settle()` once before it is first shown (macOS 27 needs it).
final class ToolbarSwitch: NSView {
    private let `switch`: OnOffSwitch
    private var intrinsic: NSSize

    init(_ onOff: OnOffSwitch) {
        `switch` = onOff
        `switch`.controlSize = .large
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
        // Its alignment rect, which is what is drawn: on macOS 15 the frame reaches past the switch.
        let placed = convert(`switch`.alignmentRect(forFrame: `switch`.frame), to: nil)
        let gapAbove = window.frame.height - placed.maxY
        let gapBeside = window.frame.width - convert(bounds, to: nil).maxX
        let wanted = NSSize(width: placed.width + gapAbove - gapBeside, height: placed.height)
        guard wanted != intrinsic else { return }
        intrinsic = wanted
        invalidateIntrinsicContentSize()
    }
}
