import SwiftUI

/// A gesture page's icon: the hand diagram at sidebar size, one dot per fingertip, centred in
/// the frame. Laid out in whole pixels and drawn as one `Canvas`: at this size half a pixel
/// shows, and separately snapped views would round the two sides of a symmetric hand apart.
struct GestureIcon: View {
    let fingers: Int
    /// What the dots are drawn in; the row decides what reads against its own fill.
    let ink: Color

    @Environment(\.displayScale) private var scale

    /// The dot's size in points, and its outline and fill. The pad's dot does not carry down to a
    /// drawing a twentieth of its width.
    private static let dot: CGFloat = 5
    private static let outline: CGFloat = 1.5
    private static let fill: CGFloat = 0.35

    /// How far the thumb hangs below the middle pair, in points. Further than the pad's in
    /// spacings: here the dots fill the whole spacing, so a drop that reads right there reads high.
    private static let thumbDrop: CGFloat = 12

    var body: some View {
        let dot = Self.dotWidth(at: scale)
        Canvas { context, size in
            for centre in Self.centres(fingers: fingers, in: size, at: scale) {
                let bounds = CGRect(x: centre.x - dot / 2, y: centre.y - dot / 2, width: dot, height: dot)
                context.fill(Path(ellipseIn: bounds), with: .color(ink.opacity(Self.fill)))
                context.stroke(
                    Path(ellipseIn: bounds.insetBy(dx: Self.outline / 2, dy: Self.outline / 2)),
                    with: .color(ink), lineWidth: Self.outline)
            }
        }
    }

    /// The dot's width in points, rounded down to an even number of pixels so a dot centred on a
    /// pixel corner has whole-pixel edges. Down: on a 1× display the next size up exceeds the tile.
    static func dotWidth(at scale: CGFloat) -> CGFloat {
        2 * (dot * scale / 2).rounded(.down) / scale
    }

    /// Where each dot is centred, in points from the frame's top-left corner, on pixel corners.
    /// Rounded as offsets from the apex: the diagram centres on its extent, which at five fingers
    /// leaves the apex half a pixel off the grid and would shift the thumb a pixel more.
    static func centres(fingers: Int, in frame: CGSize, at scale: CGFloat) -> [CGPoint] {
        // Everything up to the last line is in pixels.
        let dot = dotWidth(at: scale) * scale
        // Neighbouring dots touch, in an even number of pixels so the level middle pair lands on
        // the grid; touching fits the widest hand inside the tile.
        let tips = HandDiagram.fingertips(
            of: fingers, spacing: dot, thumbDrop: (thumbDrop * scale).rounded())
        let apex = tips.map(\.dy).max() ?? 0
        let hand = tips.map { tip in
            CGPoint(x: tip.dx.rounded(), y: (apex - tip.dy).rounded())
        }
        let height = (hand.map(\.y).max() ?? 0) + dot
        let left = (frame.width * scale / 2).rounded()
        let top = ((frame.height * scale - height) / 2).rounded() + dot / 2
        return hand.map { CGPoint(x: (left + $0.x) / scale, y: (top + $0.y) / scale) }
    }
}
