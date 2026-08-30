// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// A gesture page: the pad performing this page's gesture on a loop, and the tap counts the
/// product offers, as rows that demonstrate rather than configure.
/// No spacing, and no inset above the rows: the grouped `Form` brings its own, and the pane
/// states the inset over the pad.
struct GesturePage: View {
    let fingers: Int

    /// Kept when the pointer leaves, so the pad goes on performing what was last asked about.
    @State private var highlighted: Int?

    private static let atRest = 1

    var body: some View {
        VStack(spacing: 0) {
            DemoPad(gesture: Gesture(fingers: fingers, taps: highlighted ?? Self.atRest))
            TapActions(highlighted: $highlighted)
        }
    }
}
