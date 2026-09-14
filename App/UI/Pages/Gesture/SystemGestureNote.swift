import AppKit
import SwiftUI

/// One line saying macOS is using a gesture and which setting has it, ending in a button that opens
/// the pane. The help tag on the words says where in the pane and what it is set to. Shown whatever
/// the app's switch says; it leaves when the setting is turned off.
struct SystemGestureNote: View {
    private let line: String
    private let option: SystemGesture

    init(option: SystemGesture) {
        self.init(option: option, line: Self.rowLine(option: option))
    }

    /// The note for a whole group, in the group's own sentence.
    init(option: SystemGesture, line: String) {
        self.option = option
        self.line = line
    }

    var body: some View {
        // The words against the button, at the trailing edge, so the triangles line up down a
        // column.
        HStack {
            words
            button
        }
    }

    var asRow: some View {
        LabeledContent { button } label: { words }
    }

    private var words: some View {
        HStack {
            WarningSymbol()
            // One `Text`, so a screen reader gets the sentence whole.
            Text(line)
                .help(Self.whereAndWhat(option))
        }
    }

    private var button: some View {
        Button { Self.openTrackpadPane() } label: {
            Image(systemName: "arrow.up.forward.app")
                .frame(width: Self.glyph, height: Self.glyph)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .help(Self.openTrackpadSettings)
        .accessibilityLabel(Self.openTrackpadSettings)
    }

    /// The same square as `RowButton`'s glyphs, so this lines up with the ±.
    private static let glyph: CGFloat = 14

    enum Placement: Equatable {
        /// Every row is this one option's: one note above the group, and the rows dimmed together.
        case group(SystemGesture)
        /// Some rows are macOS's, or not all one option's: each taken row shows the note in place
        /// of its controls.
        case rows
        case none
    }

    /// Not `private`: it is the whole of the behaviour, and a test cannot reach it through a
    /// window.
    static func placement(owners: [SystemGesture?]) -> Placement {
        let taken = owners.compactMap { $0 }
        guard let first = taken.first else { return .none }
        let allOne = taken.count == owners.count && taken.allSatisfy { $0 == first }
        return allOne ? .group(first) : .rows
    }

    private static func rowLine(option: SystemGesture) -> String {
        String(
            localized: "Used by macOS for “\(option.name)”",
            comment: """
                In place of a gesture row's controls while a macOS setting has that one gesture. \
                The value is the setting's name as System Settings spells it; the quotes around \
                it are yours.
                """)
    }

    /// The help tag: the path to the setting and what it is set to, in the words the pane shows.
    private static func whereAndWhat(_ option: SystemGesture) -> String {
        String(
            localized: "Trackpad settings › \(option.heading) › “\(option.name)” is set to \(option.choice).",
            comment: """
                Help tag on the line saying macOS is using a gesture: the path to the setting in \
                System Settings, then what it is set to. The values are the heading, the setting \
                and its chosen option, all as System Settings spells them; the separators and \
                the quotes are yours.
                """)
    }

    private static let openTrackpadSettings = String(
        localized: "Open Trackpad Settings…",
        comment: """
            Help tag and VoiceOver label of the round button ending the line that says macOS is \
            using a gesture. Opens System Settings at the Trackpad pane; the ellipsis says \
            another window follows.
            """)

    /// The old preference-pane identifier, which macOS keeps wired to the modern pane. A link goes
    /// no deeper than the pane, so the help tag names the rest. Force-unwrapped: a literal that
    /// will not parse is a typo, and fails on the first press.
    private static let pane = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad")!

    private static func openTrackpadPane() {
        NSWorkspace.shared.open(pane)
    }
}
