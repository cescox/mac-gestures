import AppKit
import Foundation
import Testing

/// What the menu bar icon says in each state, and what the drawn icon promises in every one. Which
/// state applies is `ListeningTests`'.
@MainActor
@Suite struct StatusIconTests {
    /// `xctest`'s name rather than the app's, since this bundle is hosted by nothing.
    private static let name = Bundle.main.name

    @Test func aWorkingAppSaysOnlyItsName() {
        #expect(StatusIcon.spoken(for: listening(isOn: true, answer: .allowed)) == Self.name)
    }

    /// The words are the status menu's own state line after the name, so there is one wording to
    /// keep in step.
    @Test func aMissingPermissionIsNamedRatherThanMerelyMarked() {
        #expect(
            StatusIcon.spoken(for: listening(isOn: true, answer: .missing))
                == "\(Self.name), Not seeing your trackpad")
    }

    /// Under a grant limited to chosen apps the menu's line changes, and the icon says the same.
    @Test func theIconSaysTheMenusLine() {
        let listening = listening(isOn: true, answer: .chosenAppsOnly)

        #expect(StatusIcon.spoken(for: listening) == "\(Self.name), \(listening.status)")
    }

    @Test func aSwitchedOffAppSaysSo() {
        #expect(StatusIcon.spoken(for: listening(isOn: false, answer: .allowed)) == "\(Self.name), Off")
    }

    @Test func noTwoStatesAreHeardTheSame() {
        let heard = [
            listening(isOn: true, answer: .allowed),
            listening(isOn: true, answer: .missing),
            listening(isOn: true, answer: .chosenAppsOnly),
            listening(isOn: false, answer: .allowed),
        ].map(StatusIcon.spoken(for:))

        #expect(Set(heard).count == heard.count)
    }

    /// Started, so a switched-on app that is allowed is watching.
    private func listening(isOn: Bool, answer: PermissionAnswer) -> Listening {
        let permission = Permission(
            answer: answer, read: { answer }, openThePane: {}, askMacOS: {}, clock: HandWoundClock())
        let listening = Listening(
            start: { true }, stop: {}, clock: HandWoundClock(), isOn: isOn, permission: permission)
        listening.attempt()
        return listening
    }

    /// Without this the icon keeps the colours it was composed in: the fade is alpha so that it
    /// survives templating, and would turn into a grey matching nothing around it.
    @Test func everyIconIsATemplate() {
        for state in Self.states {
            #expect(StatusIcon.image(for: state).isTemplate)
        }
    }

    @Test func everyStateIsDrawnAtTheSameSize() {
        let sizes = Set(Self.states.map { StatusIcon.image(for: $0).size.debugDescription })
        #expect(sizes.count == 1)
    }

    /// Compared against each other, not a stored image. Catches a mark that silently stopped
    /// drawing: the icon would still be the right size and a template.
    @Test func eachStateIsADifferentPicture() throws {
        let drawn = try Self.states.map {
            try #require(StatusIcon.image(for: $0).tiffRepresentation)
        }
        #expect(Set(drawn).count == drawn.count)
    }

    /// A dot straddling a pixel boundary is antialiased into a different size, and the two outer
    /// fingertips of the arch never land on the grid by themselves.
    @Test(arguments: [CGFloat(1), 2]) func fingertipsSitOnThePixelGrid(scale: CGFloat) {
        let dots = StatusIcon.dots(at: scale)
        let pixels = dots.centres.map { ($0.x * scale, $0.y * scale) }

        #expect(pixels.allSatisfy { $0.0 == $0.0.rounded() && $0.1 == $0.1.rounded() })
        #expect((dots.width * scale).truncatingRemainder(dividingBy: 2) == 0)
        #expect(dots.width > 0)
        let xs = dots.centres.map(\.x).sorted()
        #expect(xs.count == 3)
        #expect(xs[1] - xs[0] == xs[2] - xs[1])
    }

    @Test func theIconIsShapedLikeATrackpad() {
        for state in Self.states {
            let size = StatusIcon.image(for: state).size
            #expect(size.width > size.height)
        }
    }

    // MARK: - Where the ink landed

    /// Nothing else tells the diagonals apart: the trackpad outline and fingertips are unchanged by
    /// a vertical flip. Read from the ink, not the constants: a slash reversed to run from the
    /// bottom left keeps every constant and stays a third distinct picture.
    @Test func theSlashRunsFromTheTopLeft() throws {
        let unmarked = try DrawnIcon(.watching)
        let downwards = unmarked.ink(alongDiagonalFrom: .topLeft)
        let upwards = unmarked.ink(alongDiagonalFrom: .bottomLeft)
        #expect(abs(downwards - upwards) < 0.05 * downwards)

        let slashed = try DrawnIcon(.switchedOff)
        #expect(
            slashed.ink(alongDiagonalFrom: .topLeft)
                > 2 * slashed.ink(alongDiagonalFrom: .bottomLeft))
    }

    /// The badge is drawn as large as it can be, and the ring cleared around it reaching the top
    /// border is what stops it growing. The span stops short of the corners, which round away.
    @Test func theBadgeLeavesTheTopEdgeUnbroken() throws {
        let edge = try DrawnIcon(.permissionMissing).topEdge(between: 0.45...0.75)
        #expect(edge.faintest >= 0.95 * edge.strongest)
    }

    private static let states: [Listening.State] = [.watching, .switchedOff, .permissionMissing]
}

/// The alpha the icon drew, so a test can ask where the ink landed rather than what a constant
/// says. Fractions of the icon rather than pixels, so the icon's size is not pinned a second time.
/// Rows run downwards from the top, as `NSBitmapImageRep` reads them.
@MainActor
private struct DrawnIcon {
    enum Corner {
        case topLeft
        case bottomLeft
    }

    private let pixels: NSBitmapImageRep

    init(_ state: Listening.State) throws {
        let drawn = try #require(StatusIcon.image(for: state).tiffRepresentation)
        pixels = try #require(NSBitmapImageRep(data: drawn))
    }

    /// A band rather than a line: a diagonal one pixel wide would measure the rasteriser as much as
    /// the drawing.
    func ink(alongDiagonalFrom corner: Corner) -> Double {
        var total = 0.0
        for y in 0..<pixels.pixelsHigh {
            for x in 0..<pixels.pixelsWide {
                let across = Double(x) / Double(pixels.pixelsWide - 1)
                let down = Double(y) / Double(pixels.pixelsHigh - 1)
                let diagonal = corner == .topLeft ? down : 1 - down
                guard abs(across - diagonal) <= Self.band else { continue }
                total += alpha(x: x, y: y)
            }
        }
        return total
    }

    func topEdge(between span: ClosedRange<Double>) -> (faintest: Double, strongest: Double) {
        let edge = (0..<pixels.pixelsWide)
            .filter { span.contains(Double($0) / Double(pixels.pixelsWide - 1)) }
            .map { alpha(x: $0, y: 0) }
        return (edge.min() ?? 0, edge.max() ?? 0)
    }

    private func alpha(x: Int, y: Int) -> Double {
        Double(pixels.colorAt(x: x, y: y)?.alphaComponent ?? 0)
    }

    private static let band = 0.15
}
