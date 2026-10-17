import AppKit

extension NSView {
    var descendants: [NSView] {
        [self] + subviews.flatMap(\.descendants)
    }
}
