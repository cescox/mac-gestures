// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import SwiftUI

/// The shape of every sheet a gesture row opens: the pad performing the gesture beside its name
/// and finger count, then the content, then buttons. Both gesture sheets share this header and
/// width, so they read as one kind of thing.
struct GestureSheetLayout<Content: View, Buttons: View>: View {
    let gesture: Gesture
    let width: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    @Environment(SettingsStore.self) private var settingsStore

    var body: some View {
        // Zero, because every piece brings its own gap, as in `SheetLayout`.
        VStack(alignment: .leading, spacing: 0) {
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
            .scenePadding([.horizontal, .top])

            content

            Divider()
            HStack { buttons }
                .scenePadding(.horizontal)
                .padding(.vertical)
        }
        .frame(width: width)
        // A sheet is presented from a row's value, which a grouped form aligns trailing, and the
        // sheet inherits that: a wrapped line would land at the right edge.
        .multilineTextAlignment(.leading)
    }

    /// Drawn at the pages' glass and scaled as a whole, so its dots keep their usual proportion to
    /// it.
    private var pad: some View {
        let drawn = DemoPad.glass
        return DemoPad(
            fingers: gesture.fingers, performing: gesture,
            multiTapInterval: settingsStore.settings.thresholds.multiTapInterval)
            .frame(width: drawn.size.width, height: drawn.size.height)
            .scaleEffect(Self.shown.width / drawn.width)
            .frame(width: Self.shown.size.width, height: Self.shown.size.height)
    }

    /// A picture of the gesture beside its name, smaller than the page's demonstration.
    private static var shown: Pad.Glass { Pad.Glass(width: 150) }
}
