import Recognition
import SwiftUI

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
                ForEach(attached, id: \.id) { trackpad in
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
            TrackpadGlyph(millimetres: trackpad.millimetres)
            VStack(spacing: 2) {
                Text(TrackpadName(of: trackpad).text)
                if let caption {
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

extension TrackpadCard {
    /// The line under the name: how the trackpad is attached and how big it is, whichever there
    /// are.
    fileprivate var caption: String? {
        let parts = [trackpad.connection, measurement].compactMap { $0 }
        guard let first = parts.first else { return nil }
        guard let second = parts.dropFirst().first else { return first }

        // Shares Tap Tuning's catalog entry for joining two values rather than spelling a second
        // separator.
        return String(localized: "\(first) · \(second)")
    }

    /// Whole millimetres: the registry measures the sensor, which runs wider than the trackpad.
    private var measurement: String? {
        guard let millimetres = trackpad.millimetres else { return nil }
        return String(
            localized: "\(Int(millimetres.wide.value.rounded())) × \(Int(millimetres.high.value.rounded())) mm",
            comment: """
                A trackpad's size on its card in General, as "156 × 110 mm". Both values are whole \
                millimetres, width first.
                """
        )
    }
}

/// `EmptyPad` at this trackpad's proportions. It claims no model: only the proportions tell two of
/// these apart.
private struct TrackpadGlyph: View {
    let millimetres: (wide: Millimetres, high: Millimetres)?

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
        guard let millimetres, millimetres.high.value > 0 else { return Self.assumed }
        return millimetres.wide.value / millimetres.high.value
    }
}
