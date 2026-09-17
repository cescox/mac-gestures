import struct Recognition.Gesture
import SwiftUI

/// One row per tap count the product offers, in the shape System Settings gives a list, or the
/// single tap alone while Multiple taps is off, with a footer saying so. `GestureRow` lights the
/// row under the pointer; this box measures how far the fill grows. Dimmed means macOS controls the
/// row; a row that merely does not apply leaves, never dims.
struct TapActions: View {
    let fingers: Int
    let boundActions: BoundActions
    /// The person's Shortcuts by name, or nil until read; handed to every row.
    let shortcuts: [String]?
    let systemGestures: SystemGestures
    let isMultiTapOn: Bool
    /// The gesture the pad is following, the page's, so the pointer and the demonstration cannot
    /// disagree.
    @Binding var highlighted: Gesture?
    /// The window's, for the footer's link: it opens Tap Tuning as a click on the sidebar row
    /// would.
    @Environment(Selection.self) private var selection

    /// Where the form laid out the rows and their box, from which `GestureRow` sizes the fill.
    @State private var slots: [CGRect] = []
    @State private var box: CGRect = .zero

    var body: some View {
        let owners = owners
        let placement = Self.placement(
            owners: OfferedGestures.tapCounts.map { owners[$0] }, isMultiTapOn: isMultiTapOn)
        let inset = GestureRow.inset(rows: slots, in: box)
        Form {
            // A section of the same form, so the form draws and spaces it as it does any section.
            if case let .group(option) = placement.note {
                Section {
                    SystemGestureNote(option: option, line: Self.line(option: option)).asRow
                        .background { GestureRow.tinted(inset: inset) }
                }
            }
            Section {
                ForEach(OfferedGestures.tapCounts.prefix(placement.shown), id: \.self) { count in
                    GestureRow(
                        gesture: Gesture(fingers: fingers, taps: count), label: Taps.label(count),
                        owner: Self.owner(owners[count], note: placement.note),
                        boundActions: boundActions, shortcuts: shortcuts,
                        highlighted: $highlighted, inset: inset)
                }
            } footer: {
                if placement.hasFooter {
                    multiTapOff
                }
            }
        }
        .boxed()
        // Read inside the named space, before it is named, so the frame is the box's, origin
        // included.
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(GestureRow.space)) }) {
            box = $0
        }
        .coordinateSpace(.named(GestureRow.space))
        .onPreferenceChange(GestureRow.Slots.self) { slots = $0 }
    }

    /// Asked on every draw, a lookup on values already held, so the note leaves and the rows return
    /// the moment System Settings writes the setting.
    private var owners: [Int: SystemGesture] {
        Dictionary(uniqueKeysWithValues: OfferedGestures.tapCounts.compactMap { taps in
            systemGestures.owner(of: Gesture(fingers: fingers, taps: taps)).map { (taps, $0) }
        })
    }

    /// Which rows the list shows and what it says beside them. One answer from two facts, so their
    /// precedence is decided here and nowhere else.
    struct Placement: Equatable {
        let shown: Int
        enum Note: Equatable {
            /// Every row is this one option's: one note above the rows, which are dimmed together.
            case group(SystemGesture)
            /// Some rows are macOS's, or not all one option's: each taken row shows the note in
            /// place of its controls.
            case rows
            case none
        }

        /// Above the rows only when macOS has every tap of this finger count, shown or not;
        /// otherwise on the taken rows that show.
        let note: Note
        /// Never under a note above the rows: that note says macOS has every tap, which outranks a
        /// switch.
        let hasFooter: Bool
    }

    /// Not `private`: it is the whole of the behaviour and a test cannot reach it through a window.
    static func placement(owners: [SystemGesture?], isMultiTapOn: Bool) -> Placement {
        let shown = isMultiTapOn ? owners : Array(owners.prefix(1))
        let taken = owners.compactMap { $0 }
        // Judged over every count, hidden ones included: the footer would offer rows that would not
        // fire.
        if let first = taken.first, taken.count == owners.count, taken.allSatisfy({ $0 == first }) {
            return Placement(shown: shown.count, note: .group(first), hasFooter: false)
        }
        let note: Placement.Note = shown.contains { $0 != nil } ? .rows : .none
        return Placement(shown: shown.count, note: note, hasFooter: !isMultiTapOn)
    }

    /// Dimmed only under a note above the rows; a row carrying its own note is live to read.
    private static func owner(_ owner: SystemGesture?, note: Placement.Note) -> GestureRow.Owner {
        guard let owner else { return .app }
        return note == .rows ? .macOS(owner) : .macOSSaidAbove
    }

    private static func line(option: SystemGesture) -> String {
        String(
            localized: "Taps are used by macOS for “\(option.name)”",
            comment: """
                Heads the list of tap counts on a gesture page while one macOS setting has every \
                tap of that many fingers; the rows under it are dimmed. The value is the setting's \
                name as System Settings spells it; the quotes around it are yours.
                """)
    }

    /// One `Text` with the link inside, so it wraps and reads as one sentence.
    private var multiTapOff: some View {
        Text(
            "Multiple taps are off. Turn them on in [Tap Tuning](tap-tuning).",
            comment: """
                Under the box of tap counts on a gesture page while the Multiple taps switch on Tap \
                Tuning is off, when only the Single tap row is shown. The words in square brackets \
                are the link that opens the Tap Tuning page and must match its sidebar title; the \
                part in round brackets is not shown and must stay as it is.
                """
        )
        // The footer has one link, so whatever it carries means Tap Tuning; nothing parses it.
        .environment(\.openURL, OpenURLAction { _ in
            selection.page = .utility(.tapTuning)
            return .handled
        })
    }
}
