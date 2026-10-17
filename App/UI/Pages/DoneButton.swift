import SwiftUI

/// Closes a sheet as its default action, with one title for every sheet.
struct DoneButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Done", comment: "Closes a sheet: Tuning's Advanced sheet, whose changes have already taken effect, and a gesture's sheet, keeping the action chosen in it.")
        }
        .keyboardShortcut(.defaultAction)
    }
}
