import SwiftUI

/// A trackpad with nothing on it: the one drawing of a trackpad in the window. It fills what it
/// is given. The corner is a share of the width, so a smaller pad keeps the same shape.
struct EmptyPad: View {
    /// A share of the width, so a pad drawn smaller keeps the same shape.
    private static let cornerFraction: CGFloat = 12 / 380

    /// The glass's tint, top to bottom: flat, it reads as a void. `.primary` so it stays legible in
    /// both appearances.
    private static let topOpacity: CGFloat = 0.11
    private static let bottomOpacity: CGFloat = 0.035
    private static let edgeOpacity: CGFloat = 0.18

    var body: some View {
        GeometryReader { geometry in
            let shape = Self.shape(across: geometry.size.width)
            shape
                .fill(LinearGradient(
                    colors: [
                        Color.primary.opacity(Self.topOpacity),
                        Color.primary.opacity(Self.bottomOpacity),
                    ],
                    startPoint: .top, endPoint: .bottom))
                .overlay { shape.strokeBorder(Color.primary.opacity(Self.edgeOpacity), lineWidth: 1) }
        }
    }

    static func shape(across width: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: width * cornerFraction, style: .continuous)
    }
}
