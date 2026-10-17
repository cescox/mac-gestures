import SwiftUI
import struct Recognition.PalmGuard

extension Pad {
    /// The palm guard as the pad draws it: a hatched border along the bottom and the lower half of
    /// each side, in the grey of an unlit dot.
    struct GuardedArea: View {
        let palmGuard: PalmGuard

        init(of palmGuard: PalmGuard) {
            self.palmGuard = palmGuard
        }

        // MARK: - Where it is

        /// Where the guard's inner edge runs, in the pad's points: `PalmGuard.covers`'s shape, held
        /// to it by `GuardedAreaTests`. Approximate at the rounded ends of the side bands.
        static func edge(of palmGuard: PalmGuard, on glass: Pad.Glass) -> Path {
            let glass = CGRect(origin: .zero, size: glass.size)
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

        static func area(of palmGuard: PalmGuard, on glass: Pad.Glass) -> Path {
            var area = edge(of: palmGuard, on: glass)
            area.addLine(to: CGPoint(x: glass.size.width, y: glass.size.height))
            area.addLine(to: CGPoint(x: 0, y: glass.size.height))
            area.closeSubpath()
            return area
        }

        // MARK: - How it is drawn

        /// Thin diagonal hatching inside a line along the inner edge; a flat tint would read as a
        /// disabled control. The opacity sits between an unlit dot's fill and border, so a dot
        /// landing in the area is still what the eye finds. Re-check it if the dot's grey or ink
        /// moves.
        private enum Ink {
            static let spacing: CGFloat = 6
            static let lineWidth: CGFloat = 1
            static let opacity: CGFloat = 0.18
        }

        /// Diagonal lines across the whole glass, so they run through the corners where the bands
        /// meet.
        private static func hatching(on glass: Pad.Glass) -> Path {
            var path = Path()
            let height = glass.size.height
            for x in stride(from: -height, through: glass.size.width, by: Ink.spacing) {
                path.move(to: CGPoint(x: x, y: height))
                path.addLine(to: CGPoint(x: x + height, y: 0))
            }
            return path
        }

        @Environment(\.glass) private var glass

        var body: some View {
            ZStack {
                Self.hatching(on: glass)
                    .stroke(Pad.grey.opacity(Ink.opacity), lineWidth: Ink.lineWidth)
                    .clipShape(Self.area(of: palmGuard, on: glass))
                Self.edge(of: palmGuard, on: glass)
                    .stroke(Pad.grey.opacity(Ink.opacity), lineWidth: Ink.lineWidth)
            }
        }
    }
}
