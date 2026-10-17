import Foundation
import Testing

@Suite @MainActor struct DemoPadTests {
    /// A `Point` is a share of an axis and the pad is wider than tall, so the stage hands a script
    /// two reaches that come to the same distance on the glass.
    @Test func aTravelReachesAsFarUpThePadAsAcross() {
        let glass = Pad.Glass.full
        let reach = Demo.Stage(on: glass, fingers: 3, spacing: 1, thumbDrop: 0, reach: 0.25).reach

        let across = reach.across * glass.size.width
        let up = reach.up * glass.size.height

        #expect(abs(across - up) < 1e-9)
    }
}
