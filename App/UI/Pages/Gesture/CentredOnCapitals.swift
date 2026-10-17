import AppKit
import SwiftUI

extension View {
    /// Centres a glyph on the capitals of its line rather than the baseline.
    func centredOnCapitals() -> some View {
        alignmentGuide(.firstTextBaseline) { $0.height / 2 + NSFont.capitalsHalfHeight }
    }
}

extension NSFont {
    /// Half the height of body-text capitals. A constant, not main-actor state, so an alignment
    /// guide's `@Sendable` closure can read it.
    static let capitalsHalfHeight = preferredFont(forTextStyle: .body).capHeight / 2
}
