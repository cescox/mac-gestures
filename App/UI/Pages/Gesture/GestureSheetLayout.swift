// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// The shape of every sheet a gesture row opens: the pad performing the gesture beside its name
/// and finger count, then the content, then buttons. Both gesture sheets share this header and
/// width, so they read as one kind of thing.
struct GestureSheetLayout<Content: View, Buttons: View>: View {
    let gesture: Gesture
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    /// Wide enough that the longest line under the form and the longest instruction break in two.
    private static var width: CGFloat { 480 }

    var body: some View {
        SheetLayout(width: Self.width) {
            HStack(spacing: 16) {
                pad
                VStack(alignment: .leading, spacing: 2) {
                    Text(gesture.shortName)
                        .font(.title3.weight(.semibold))
                    Text(Gesture.title(fingers: gesture.fingers))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        } content: {
            content
        } buttons: {
            buttons
        }
    }

    /// The gesture performed, at the size of `shown`.
    private var pad: some View {
        DemoPad(fingers: gesture.fingers, performing: gesture)
            .scaled(from: .demonstration, to: Self.shown)
    }

    /// A picture of the gesture beside its name, smaller than the page's demonstration.
    private static var shown: Pad.Glass { Pad.Glass(width: 150) }
}
