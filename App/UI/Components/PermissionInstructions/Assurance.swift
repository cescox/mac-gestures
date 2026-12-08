import SwiftUI

/// The permission's promise beside a lock: under onboarding's ask, and under macOS's warnings in
/// the panel, where they frighten most.
struct Assurance: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "lock.fill").imageScale(.small)
            Text(Permission.promise).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}
