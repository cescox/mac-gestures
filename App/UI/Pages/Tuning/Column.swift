import AppKit
import SwiftUI

/// A column wide enough for the widest label it will hold, measured in the font its rows draw in.
///
/// Measured, not stated, since a stated width promises particular words at one size. The font is
/// handed back so measuring and drawing share one face. Build one where it is used: `NSFont` is
/// not `Sendable`, so a shared static is refused.
struct Column {
    /// The font its rows are drawn in.
    let font: NSFont
    /// Every label the column has to hold, whatever a row says right now.
    let labels: [String]

    /// The widest label laid out in that font, or zero where there are none.
    var width: CGFloat {
        labels
            .map { NSString(string: $0).size(withAttributes: [.font: font]).width }
            .max() ?? 0
    }

    /// The same font as SwiftUI draws it, so what was measured is what is laid out.
    var drawn: Font { Font(font) }
}
