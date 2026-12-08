import AppKit

/// `OnOffSwitch` in the toolbar, after the app's name in small grey type: beside a page's title, a
/// bare switch reads as that page's. It stands `fromEdge` off the window's edge, which a toolbar
/// item cannot ask for: the toolbar's own margin differs by macOS, so it is read off the layout.
final class ToolbarSwitch: NSView {
    private let `switch`: OnOffSwitch
    // Not an element of its own: the switch already carries the name for VoiceOver.
    private let name = NSTextField(labelWithString: Bundle.main.name)
    private var intrinsic: NSSize

    init(_ onOff: OnOffSwitch) {
        `switch` = onOff
        `switch`.controlSize = .large
        // What the switch says for now, so there is a layout to read from; corrected in `settle`.
        intrinsic = NSSize(
            width: name.fittingSize.width + Self.gap + `switch`.fittingSize.width,
            height: `switch`.fittingSize.height)
        super.init(frame: .zero)
        // A group, so a screen reader reaches the switch: a toolbar item stands in for a button
        // view and wraps anything else.
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        name.font = .systemFont(ofSize: NSFont.systemFontSize)
        name.textColor = .secondaryLabelColor
        name.setAccessibilityElement(false)
        addSubview(name)
        addSubview(`switch`)
        name.translatesAutoresizingMaskIntoConstraints = false
        `switch`.translatesAutoresizingMaskIntoConstraints = false
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            name.centerYAnchor.constraint(equalTo: `switch`.centerYAnchor),
            `switch`.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: Self.gap),
            `switch`.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// Between the name and the switch: AppKit's standard space between a label and its control.
    private static let gap: CGFloat = 8

    /// Between the switch and the window's right edge: the titlebar's space above it on macOS 26
    /// and later, so it sits square in the corner.
    static let fromEdge: CGFloat = 12

    override var intrinsicContentSize: NSSize { intrinsic }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        `switch`.invalidateIntrinsicContentSize()
    }

    /// Lays the window out, reads how far from the edge the switch landed, and widens or narrows
    /// this view by the difference. Once, before the window first shows, and from a finished layout
    /// only: macOS 15 places the item somewhere else on the passes in between.
    func settle() {
        guard let window else { return }
        // Laid out again so the switch has its full size: the first pass lays this view out before
        // the switch has it.
        needsLayout = true
        window.layoutIfNeeded()
        // Its alignment rect, which is what is drawn: on macOS 15 the frame reaches past the switch.
        let placed = convert(`switch`.alignmentRect(forFrame: `switch`.frame), to: nil)
        intrinsic = NSSize(
            width: intrinsic.width + Self.fromEdge - (window.frame.width - placed.maxX),
            height: placed.height)
        invalidateIntrinsicContentSize()
        window.layoutIfNeeded()
    }
}
