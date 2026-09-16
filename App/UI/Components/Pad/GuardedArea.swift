import SwiftUI
import struct Recognition.PalmGuard

/// The palm guard as the pad draws it: a hatched border along the bottom and the lower half of each
/// side, in the grey of an unlit dot.
struct GuardedArea: View {
    let palmGuard: PalmGuard

    init(of palmGuard: PalmGuard) {
        self.palmGuard = palmGuard
    }

    // MARK: - Where it is

    /// Where the guard's inner edge runs, in the pad's points, scaled by the pad's reserved
    /// proportions, not any one trackpad's: an edge contact on another size draws a pixel or two
    /// off. Approximate at the rounded ends: the sliver the round cuts off is drawn just outside.
    static func edge(of palmGuard: PalmGuard) -> Path {
        let glass = CGRect(origin: .zero, size: Pad.drawnSize)
        let bottomDepth = palmGuard.width.value / Pad.reservedProportions.height * glass.height
        let sideDepth = palmGuard.width.value / Pad.reservedProportions.width * glass.width
        let sideTop = glass.height * (1 - PalmGuard.sideHeight)
        var edge = Path()
        edge.move(to: CGPoint(x: 0, y: sideTop))
        edge.addArc(
            center: CGPoint(x: 0, y: sideTop + sideDepth), radius: sideDepth,
            startAngle: .degrees(-90), endAngle: .zero, clockwise: false)
        edge.addLine(to: CGPoint(x: sideDepth, y: glass.height - bottomDepth))
        edge.addLine(to: CGPoint(x: glass.width - sideDepth, y: glass.height - bottomDepth))
        edge.addLine(to: CGPoint(x: glass.width - sideDepth, y: sideTop + sideDepth))
        edge.addArc(
            center: CGPoint(x: glass.width, y: sideTop + sideDepth), radius: sideDepth,
            startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        return edge
    }

    static func area(of palmGuard: PalmGuard) -> Path {
        var area = edge(of: palmGuard)
        area.addLine(to: CGPoint(x: Pad.drawnSize.width, y: Pad.drawnSize.height))
        area.addLine(to: CGPoint(x: 0, y: Pad.drawnSize.height))
        area.closeSubpath()
        return area
    }

    // MARK: - How it is drawn

    /// Thin diagonal hatching inside a line along the inner edge; a flat tint would read as a
    /// disabled control. The opacity sits between an unlit dot's fill and border, so a dot landing
    /// in the area is still what the eye finds. Re-check it if the dot's grey or ink moves.
    private enum Ink {
        static let spacing: CGFloat = 6
        static let lineWidth: CGFloat = 1
        static let opacity: CGFloat = 0.18
    }

    /// Diagonal lines across the whole glass, so they run through the corners where the bands meet.
    private static let hatching: Path = {
        var path = Path()
        let height = Pad.drawnSize.height
        for x in stride(from: -height, through: Pad.drawnSize.width, by: Ink.spacing) {
            path.move(to: CGPoint(x: x, y: height))
            path.addLine(to: CGPoint(x: x + height, y: 0))
        }
        return path
    }()

    var body: some View {
        ZStack {
            Self.hatching
                .stroke(Pad.grey.opacity(Ink.opacity), lineWidth: Ink.lineWidth)
                .clipShape(Self.area(of: palmGuard))
            Self.edge(of: palmGuard)
                .stroke(Pad.grey.opacity(Ink.opacity), lineWidth: Ink.lineWidth)
        }
    }
}
