import SwiftUI

extension Form {
    /// This form as a box: the grouped drawing without the scroller and inset a grouped form
    /// brings. On a page both are the page's; a sheet's form keeps them.
    func boxed() -> some View {
        formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, -Self.inset)
    }

    /// What a grouped form puts above and below its box. Nothing supported turns it off, so it is
    /// taken back here.
    private static var inset: CGFloat { 20 }
}
