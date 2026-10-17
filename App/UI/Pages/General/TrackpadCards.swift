import Recognition
import SwiftUI
import Trackpads

/// The trackpads attached right now, two across.
struct TrackpadCards: View {
    /// The trackpads as of the last reading, so empty means none found, not none looked for.
    let attached: [Trackpad]

    /// Wraps past two rather than dropping a third off the edge.
    private static let pair = [GridItem(.flexible()), GridItem(.flexible())]
    private static let gap: CGFloat = 16

    /// A lone trackpad takes the whole row, so it does not read as half of a missing pair.
    private var columns: [GridItem] {
        attached.count == 1 ? [GridItem(.flexible())] : Self.pair
    }

    var body: some View {
        if attached.isEmpty {
            // Says what was found, never why: an empty registry also answers a refused read.
            Text(
                "No trackpads found",
                comment: """
                    General's Trackpads group when the list is empty. Deliberately says only that \
                    none were found, since the app cannot tell an empty machine from a reading it \
                    was not allowed to make.
                    """
            )
            .foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: columns, spacing: Self.gap) {
                ForEach(Trackpad.inListOrder(attached), id: \.id) { trackpad in
                    TrackpadCard(trackpad: trackpad)
                }
            }
        }
    }
}

/// One trackpad: a picture at its own proportions, its name, and what else is worth saying.
private struct TrackpadCard: View {
    let trackpad: Trackpad

    var body: some View {
        VStack(spacing: 8) {
            TrackpadGlyph(width: trackpad.width, height: trackpad.height)
            VStack(spacing: 2) {
                Text(trackpad.name)
                if let caption = trackpad.caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            // Combined here, not around the card, so the picture is not part of the element's
            // frame.
            .accessibilityElement(children: .combine)
        }
        // Top-aligned so the pictures line up across cards when a name wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// `EmptyPad` at this trackpad's proportions. It claims no model: only the proportions tell
/// two of these apart.
private struct TrackpadGlyph: View {
    /// What the registry says this trackpad measures, nil where it said nothing.
    let width: Millimetres?
    let height: Millimetres?

    /// The ratio drawn for a trackpad reporting no size: between the two real shapes.
    private static let assumed: Double = 1.5
    private static let height: CGFloat = 76

    var body: some View {
        EmptyPad()
            // Explicit size: `aspectRatio` collapses on a view with none of its own.
            .frame(width: Self.height * widthOverHeight, height: Self.height)
            // The card already names it; announcing the picture would read every trackpad twice.
            .accessibilityHidden(true)
    }

    private var widthOverHeight: Double {
        guard let width, let height else { return Self.assumed }
        return width.value / height.value
    }
}

extension Trackpad {
    /// The built-in trackpad first, then the rest. Sorted by the registry's id because IOKit's
    /// enumeration order promises nothing, and two trackpads would swap places between readings.
    static func inListOrder(_ trackpads: [Trackpad]) -> [Trackpad] {
        trackpads.sorted { ($0.isBuiltIn ? 0 : 1, $0.id) < ($1.isBuiltIn ? 0 : 1, $1.id) }
    }
}
