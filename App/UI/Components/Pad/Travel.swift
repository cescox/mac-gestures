import SwiftUI
import struct Recognition.Point

extension Pad {
    /// Everything a travel sets moving: the dot's slide along its route and the tail it wears. The
    /// tail is the speed made visible: longest mid-way, gone with the last frame of motion.
    enum Travel {
        /// How long a travel in a line takes.
        static let duration: TimeInterval = 0.80
        /// How long once round a loop takes. A starting point.
        static let lap: TimeInterval = 1.6

        static func along(_ time: Double) -> Double {
            (1 - cos(.pi * time)) / 2
        }

        /// The slope of `along(_:)`, so the tail can never disagree with the motion.
        static func speed(_ time: Double) -> Double {
            sin(.pi * time)
        }

        /// The way a dot travels to where it is, in shares of the glass.
        enum Route: Equatable {
            /// In a straight line from a point.
            case line(from: Point)
            /// Once round a circle about a point, starting and ending where the dot is.
            case loop(around: Point)

            var duration: TimeInterval {
                switch self {
                case .line: Travel.duration
                case .loop: Travel.lap
                }
            }

            /// Where the route is `progress` of its length along, ending at `to`, in the glass's
            /// points. Placed before any geometry, so a loop is round however the glass is shaped.
            func point(_ progress: Double, to: Point, on glass: Glass) -> CGPoint {
                let end = glass.place(to)
                switch self {
                case let .line(from):
                    let start = glass.place(from)
                    return CGPoint(
                        x: start.x + (end.x - start.x) * progress,
                        y: start.y + (end.y - start.y) * progress)
                case let .loop(around):
                    let centre = glass.place(around)
                    let radius = hypot(end.x - centre.x, end.y - centre.y)
                    let angle = atan2(end.y - centre.y, end.x - centre.x) + 2 * .pi * progress
                    return CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
                }
            }

            /// How long the route is, in the glass's points.
            func length(to: Point, on glass: Glass) -> CGFloat {
                let end = glass.place(to)
                switch self {
                case let .line(from):
                    let start = glass.place(from)
                    return hypot(end.x - start.x, end.y - start.y)
                case let .loop(around):
                    let centre = glass.place(around)
                    return 2 * .pi * hypot(end.x - centre.x, end.y - centre.y)
                }
            }
        }
    }
}

extension Pad.Dot {
    /// The dot travelled along its route, drawn back along it by how far it has still to go,
    /// wearing a tail as long as it is fast. Drawn, not laid out: position and tail both come from
    /// `slid` each frame, as two animations would be two clocks.
    struct Travelled<Disc: View>: View {
        let route: Pad.Travel.Route?
        let to: Point
        let behind: CGFloat
        let colour: Color
        @ViewBuilder let disc: () -> Disc

        @State private var slid = 1.0
        @Environment(\.glass) private var glass

        var body: some View {
            disc()
                .modifier(Moment(
                    slid: slid, route: route, to: to, behind: behind, colour: colour, glass: glass))
                // Keyed on the route as well: a loop ends where it starts.
                .task(id: Leg(route: route, to: to)) {
                    guard let route else { return }
                    slid = 0
                    withAnimation(.linear(duration: route.duration)) { slid = 1 }
                }
        }

        private struct Leg: Equatable {
            let route: Pad.Travel.Route?
            let to: Point
        }
    }
}

private struct Moment: ViewModifier, @preconcurrency Animatable {
    var slid: Double
    let route: Pad.Travel.Route?
    let to: Point
    let behind: CGFloat
    let colour: Color
    let glass: Pad.Glass

    var animatableData: Double {
        get { slid }
        set { slid = newValue }
    }

    func body(content: Content) -> some View {
        let end = glass.place(to)
        let at = route?.point(Pad.Travel.along(slid), to: to, on: glass) ?? end
        content
            .background {
                if let route {
                    Tail(
                        route: route, to: to, slid: slid, glass: glass, behind: behind,
                        colour: colour)
                }
            }
            .offset(x: at.x - end.x, y: at.y - end.y)
    }
}

/// The tail a sliding dot wears: copies of the disc, dense at the disc and thinning behind.
private struct Tail: View {
    let route: Pad.Travel.Route
    let to: Point
    let slid: Double
    let glass: Pad.Glass
    let behind: CGFloat
    let colour: Color

    private static let longest: CGFloat = 0.81
    private static let copies = 12
    private static let density: Double = 0.10

    private static let side = (Pad.radius * 2 * longest + Pad.radius * 2) * 2

    /// Each copy's offset from the disc, nearest first, spaced back along the route itself so the
    /// tail bends with a loop.
    private var trail: [CGVector] {
        let length = route.length(to: to, on: glass)
        guard length > 0 else { return [] }
        let progress = Pad.Travel.along(slid)
        let at = route.point(progress, to: to, on: glass)
        let tail = Pad.radius * 2 * Self.longest * Pad.Travel.speed(slid)
        return (1...Self.copies).map { copy in
            let back = tail * Double(copy) / Double(Self.copies)
            let point = route.point(max(0, progress - back / length), to: to, on: glass)
            return CGVector(dx: point.x - at.x, dy: point.y - at.y)
        }
    }

    var body: some View {
        let trail = trail
        Canvas { context, size in
            guard !trail.isEmpty else { return }
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let disc = CGRect(
                x: centre.x - behind, y: centre.y - behind, width: behind * 2, height: behind * 2)
            // Cut away under the disc, which is not opaque and would show the smear through.
            context.clip(to: Path(ellipseIn: disc), options: .inverse)
            for (index, offset) in trail.enumerated() {
                let fade = 1 - Double(index) / Double(trail.count)
                context.fill(
                    Path(ellipseIn: disc.offsetBy(dx: offset.dx, dy: offset.dy)),
                    with: .color(colour.opacity(Self.density * fade)))
            }
        }
        .frame(width: Self.side, height: Self.side)
    }
}
