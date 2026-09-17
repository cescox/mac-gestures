// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// One row of a box on a gesture page: the gesture's name, what it is bound to, and the one rule
/// by which a row lights, dims and drives the pad. The fill is grown back out to the box: the
/// form insets content well inside its hairlines, and a row cannot see its own bounds.
struct GestureRow: View {
    enum Owner: Equatable {
        case app
        /// macOS's, said on this row: a note where the controls were, claiming nothing; the binding
        /// stays stored.
        case macOS(SystemGesture)
        /// macOS's, said once above the rows: the row keeps its controls, dimmed and inert.
        case macOSSaidAbove
    }

    let gesture: Gesture
    let label: String
    let owner: Owner
    let boundActions: BoundActions
    /// The person's Shortcuts by name, or nil until read; handed to every row.
    let shortcuts: [String]?
    @Binding var highlighted: Gesture?
    let inset: CGFloat

    var body: some View {
        let isDimmed = owner == .macOSSaidAbove
        let claims = owner == .app
        LabeledContent {
            if case let .macOS(option) = owner {
                SystemGestureNote(option: option)
            } else {
                ActionRow(gesture: gesture, boundActions: boundActions, shortcuts: shortcuts)
            }
        } label: {
            Text(label)
                // Disabling dims the controls and leaves a label alone, so the row is dimmed whole.
                .foregroundStyle(isDimmed ? Color(nsColor: .disabledControlTextColor) : Color.primary)
        }
        // Stored bindings are left as they are: the row goes quiet, not empty.
        .disabled(isDimmed)
        .onHover { if $0, claims { highlighted = gesture } }
        .background {
            if highlighted == gesture, claims { Rectangle().fill(.quinary).padding(-inset) }
            if case .macOS = owner { Self.tinted(inset: inset) }
        }
        .background {
            GeometryReader { slot in
                Color.clear.preference(key: Slots.self, value: [slot.frame(in: .named(Self.space))])
            }
        }
    }

    /// The ground of a row macOS is using, grown out to the row as the highlight is.
    static func tinted(inset: CGFloat) -> some View {
        Rectangle().fill(Color.yellow.opacity(WarningSymbol.tint)).padding(-inset)
    }

    // MARK: - What the box measures

    /// The coordinate space a box names on itself, so the rows' slots and the box share an origin.
    static let space = "rows"

    /// Where the rows say the form laid them out; a box answers with `inset(rows:in:)`.
    struct Slots: PreferenceKey {
        static var defaultValue: [CGRect] { [] }
        static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
    }

    /// Half the narrowest gap between rows, never past the box's top or bottom: a larger fill would
    /// light a row into its neighbour, which the form does not clip. Zero before the first layout
    /// is harmless.
    static func inset(rows: [CGRect], in box: CGRect) -> CGFloat {
        let inOrder = rows.sorted { $0.minY < $1.minY }
        guard let first = inOrder.first, let last = inOrder.last else { return 0 }
        let betweenRows = zip(inOrder, inOrder.dropFirst()).map { ($1.minY - $0.maxY) / 2 }
        return (betweenRows + [first.minY - box.minY, box.maxY - last.maxY]).min() ?? 0
    }
}
