import SwiftUI
import struct Recognition.Point

/// Everything a travel sets moving: the dot's slide and the tail it wears. The tail is the speed
/// made visible: longest mid-way, gone with the last frame of motion.
enum Travel {
    static let duration: TimeInterval = 0.80

    /// The slide's clock: straight, so one clock drives position and tail.
    static let sliding = Animation.linear(duration: duration)

    /// How far along its slide a dot is, at `time` of the way through: a sine ease, gentle at both
    /// ends.
    static func along(_ time: Double) -> Double {
        (1 - cos(.pi * time)) / 2
    }

    /// The slope of `along(_:)`, so the tail can never disagree with the motion.
    static func speed(_ time: Double) -> Double {
        sin(.pi * time)
    }
}

/// The dot travelled from where it was, drawn back along its travel by how far it has still to go,
/// wearing a tail as long as it is fast. Drawn, not laid out: position and tail both come from
/// `slid` each frame, as two animations would be two clocks.
struct Travelled<Disc: View>: View {
    let from: Point?
    let to: Point
    let behind: CGFloat
    @ViewBuilder let disc: () -> Disc

    /// How far through its slide the dot is: 1 at `to`, run from 0 on a straight clock when a
    /// travel is handed over. Position and tail both read it, so they cannot disagree.
    @State private var slid = 1.0
    @Environment(\.glass) private var glass

    var body: some View {
        disc()
            .modifier(Moment(slid: slid, from: from, to: to, behind: behind, glass: glass))
            // A travel handed over runs the slide from its start; a report is placed at once.
            .task(id: to) {
                guard from != nil else { return }
                slid = 0
                withAnimation(Travel.sliding) { slid = 1 }
            }
    }
}

private struct Moment: ViewModifier, @preconcurrency Animatable {
    var slid: Double
    let from: Point?
    let to: Point
    let behind: CGFloat
    let glass: Pad.Glass

    var animatableData: Double {
        get { slid }
        set { slid = newValue }
    }

    func body(content: Content) -> some View {
        let from = from.map(glass.place), to = glass.place(to)
        let travel = from.map { CGVector(dx: to.x - $0.x, dy: to.y - $0.y) } ?? .zero
        let left = 1 - Travel.along(slid)
        content
            .background {
                if from != nil {
                    Tail(
                        length: Travel.speed(slid), heading: .radians(atan2(travel.dy, travel.dx)),
                        behind: behind)
                }
            }
            .offset(x: -travel.dx * left, y: -travel.dy * left)
    }
}

/// The tail a sliding dot wears: copies of the disc, dense at the disc and thinning behind.
private struct Tail: View {
    let length: Double
    let heading: Angle
    let behind: CGFloat

    private static let longest: CGFloat = 0.81
    private static let copies = 12
    private static let density: Double = 0.10

    private static let side = (Pad.radius * 2 * longest + Pad.radius * 2) * 2

    var body: some View {
        Canvas { context, size in
            let tail = Pad.radius * 2 * Self.longest * length
            guard tail > 0 else { return }
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let along = CGVector(dx: -cos(heading.radians), dy: -sin(heading.radians))
            let disc = CGRect(
                x: centre.x - behind, y: centre.y - behind, width: behind * 2, height: behind * 2)
            // Cut away under the disc, which is not opaque and would show the smear through.
            context.clip(to: Path(ellipseIn: disc), options: .inverse)
            // Resolved once per frame: the accent is read from the system and converted on each
            // call.
            let colour = Pad.colour(lit: true)
            let copies = Self.copies
            for copy in 1...copies {
                let back = tail * Double(copy) / Double(copies)
                let fade = 1 - Double(copy - 1) / Double(copies)
                context.fill(
                    Path(ellipseIn: disc.offsetBy(dx: along.dx * back, dy: along.dy * back)),
                    with: .color(colour.opacity(Self.density * fade)))
            }
        }
        .frame(width: Self.side, height: Self.side)
    }
}
