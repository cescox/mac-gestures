import Foundation
import Recognition
import Testing

/// The pointer's move against macOS's own: the expected gains are points per finger millimetre at a
/// steady speed, as macOS's published curves give them.
@Suite struct PointerAccelerationTests {
    private static let magicTrackpad = 0.015
    private static let builtIn = 0.008

    /// Points per millimetre for a finger moving rightwards at about `speed` millimetres a second:
    /// each frame's travel is rounded up to whole counts, where macOS's floor takes nothing.
    private static func gain(
        trackingSpeed: Double, speed: Double, frame: TimeInterval = magicTrackpad
    ) -> Double {
        let count = 25.4 / 400
        let travel = (speed * frame / count).rounded(.up) * count
        let moved = PointerAcceleration(trackingSpeed: trackingSpeed)
            .points(for: Displacement(dx: Millimetres(travel), dy: 0), frame: frame)
        return moved.dx / travel
    }

    @Test(arguments: [10.0, 100, 400, 800])
    func theSlowestSettingMovesTheSameAtEverySpeed(speed: Double) {
        #expect(abs(Self.gain(trackingSpeed: 0, speed: speed) - 3.78) < 0.1)
    }

    @Test(arguments: [
        (trackingSpeed: 1.0, speed: 100.0, gain: 14.1),
        (2, 50, 11.7),
        (3, 200, 63.3),
        (0.5, 400, 17.6),
        (3, 800, 158.9),
    ])
    func eachSettingMovesAsMacOSDoes(trackingSpeed: Double, speed: Double, gain: Double) {
        let moved = Self.gain(trackingSpeed: trackingSpeed, speed: speed)
        #expect(abs(moved / gain - 1) < 0.03, "\(moved) against \(gain)")
    }

    /// macOS reads a frame's travel as made in a speed frame of its own, so a faster trackpad's
    /// shorter frames move as far at the same finger speed.
    @Test func theBuiltInTrackpadsShorterFramesMoveAsFarAtTheSameSpeed() {
        let moved = Self.gain(trackingSpeed: 3, speed: 198, frame: Self.builtIn)
        #expect(abs(moved / 63.3 - 1) < 0.03, "\(moved)")
    }

    @Test func theTrackpadsUpwardIsTheScreensUpward() {
        let moved = PointerAcceleration(trackingSpeed: 1)
            .points(for: Displacement(dx: -1, dy: 1), frame: Self.magicTrackpad)
        #expect(moved.dx < 0)
        #expect(moved.dy < 0)
        #expect(moved.dx == moved.dy)
    }

    /// Less than a count in a frame is still a move, at the slowest gain.
    @Test func aFrameShorterThanACountMovesAtTheSlowestGain() {
        let moved = PointerAcceleration(trackingSpeed: 3)
            .points(for: Displacement(dx: 0.03, dy: 0), frame: Self.magicTrackpad)
        #expect(abs(moved.dx / 0.03 - 3.78) < 0.1)
    }

    /// The slide made before a drag began is spread over the frames it took, not read as one fast
    /// frame.
    @Test func travelOverSeveralFramesMovesAsTheSameFramesOneByOne() {
        let acceleration = PointerAcceleration(trackingSpeed: 3)
        let frame = acceleration.points(
            for: Displacement(dx: 1.5, dy: 0), frame: Self.magicTrackpad)
        let four = acceleration.points(
            for: Displacement(dx: 6, dy: 0), frame: Self.magicTrackpad, frames: 4)
        #expect(abs(four.dx - 4 * frame.dx) < 0.001)
    }

    /// The trackpad pane writes nothing below its slowest stop; anything below reads as it.
    @Test func aNegativeSettingMovesAsTheSlowest() {
        #expect(abs(Self.gain(trackingSpeed: -1, speed: 400) - 3.78) < 0.1)
    }
}
