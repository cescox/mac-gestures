import SwiftUI

extension View {
    /// Sets the view in onboarding's box: inset, on the faintest fill, with rounded corners.
    func onboardingBox() -> some View {
        padding(12)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
