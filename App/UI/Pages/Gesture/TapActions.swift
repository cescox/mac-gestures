import struct Recognition.Gesture
import SwiftUI

/// One row per tap count the product offers, in the shape System Settings gives a list. A grouped
/// form draws the panel and rows; this adds the one thing it will not: lighting the row under the
/// pointer, which names the count the pad is performing.
struct TapActions: View {
    let fingers: Int
    let boundActions: BoundActions
    /// The person's Shortcuts by name, or nil until read; handed to every row.
    let shortcuts: [String]?
    @Binding var highlighted: Int?

    /// The form's row inset, taken from the gap between two rows: nothing public reports it. Zero
    /// until the first layout, which is harmless as no row is lit before the pointer reaches one.
    @State private var inset: CGFloat = 0

    private static let space = "rows"

    var body: some View {
        Form {
            Section {
                ForEach(OfferedGestures.tapCounts, id: \.self, content: row)
            }
        }
        .boxed()
        .coordinateSpace(.named(Self.space))
        .onPreferenceChange(Slots.self) { inset = Self.inset(between: $0) }
    }

    private func row(_ count: Int) -> some View {
        LabeledContent(Taps.label(count)) {
            ActionRow(gesture: Gesture(fingers: fingers, taps: count), boundActions: boundActions,
                      shortcuts: shortcuts)
        }
        // Claimed, never released, as a System Settings row is: it stays lit until another row
        // takes it, so the gap between two rows is crossed with the row behind still lit.
        .onHover { if $0 { highlighted = count } }
        // Grown back out to the row: the fill must cover the hairlines either side of it, and the
        // form insets a row's content well inside them.
        .background { if highlighted == count { Rectangle().fill(.quinary).padding(-inset) } }
        .background {
            GeometryReader { slot in
                Color.clear.preference(key: Slots.self, value: [slot.frame(in: .named(Self.space))])
            }
        }
    }

    /// Half the narrowest gap between two rows: any more lights a row into its neighbour, which the
    /// form does not clip. Not `private`, so a test can give it rows of differing heights.
    static func inset(between slots: [CGRect]) -> CGFloat {
        let inOrder = slots.sorted { $0.minY < $1.minY }
        return (zip(inOrder, inOrder.dropFirst()).map { $1.minY - $0.maxY }.min() ?? 0) / 2
    }

    private struct Slots: PreferenceKey {
        static var defaultValue: [CGRect] { [] }
        static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
    }
}
