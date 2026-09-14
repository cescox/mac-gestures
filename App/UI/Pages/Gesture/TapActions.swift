import struct Recognition.Gesture
import SwiftUI

/// One row per tap count the product offers, in the shape System Settings gives a list. A grouped
/// form draws it; this adds the row lit under the pointer, naming the count the pad is performing.
/// Where macOS is using the taps: one note above dimmed, inert rows, or the note in place of a
/// single row's controls. Stored bindings stay stored; a row macOS has is tinted either way.
struct TapActions: View {
    let fingers: Int
    let boundActions: BoundActions
    /// The person's Shortcuts by name, or nil until read; handed to every row.
    let shortcuts: [String]?
    let systemGestures: SystemGestures
    @Binding var highlighted: Int?

    /// The form's row inset, taken from the gap between two rows: nothing public reports it. Zero
    /// until the first layout, which is harmless as no row is lit before the pointer reaches one.
    @State private var inset: CGFloat = 0

    private static let space = "rows"

    var body: some View {
        let owners = owners
        let placement = SystemGestureNote.placement(owners: OfferedGestures.tapCounts.map { owners[$0] })
        Form {
            // A section of the same form, so the form draws and spaces it as it does any section.
            if case let .group(option) = placement {
                Section {
                    SystemGestureNote(option: option, line: Self.line(option: option)).asRow
                        .background { tinted }
                }
            }
            Section {
                ForEach(OfferedGestures.tapCounts, id: \.self) { count in
                    row(count, owner: owners[count], placement: placement)
                }
            }
        }
        .boxed()
        .coordinateSpace(.named(Self.space))
        .onPreferenceChange(Slots.self) { inset = Self.inset(between: $0) }
    }

    /// Asked on every draw, a lookup on values already held, so the note leaves and the rows return
    /// the moment System Settings writes the setting.
    private var owners: [Int: SystemGesture] {
        Dictionary(uniqueKeysWithValues: OfferedGestures.tapCounts.compactMap { taps in
            systemGestures.owner(of: Gesture(fingers: fingers, taps: taps)).map { (taps, $0) }
        })
    }

    private func row(_ count: Int, owner: SystemGesture?, placement: SystemGestureNote.Placement) -> some View {
        // Dimmed only under a note above the rows; a row carrying its own note is live.
        let isDimmed = owner != nil && placement != .rows
        return LabeledContent {
            if placement == .rows, let owner {
                SystemGestureNote(option: owner)
            } else {
                ActionRow(gesture: Gesture(fingers: fingers, taps: count), boundActions: boundActions,
                          shortcuts: shortcuts)
            }
        } label: {
            Text(Taps.label(count))
                // Disabling dims the controls and leaves a label alone, so the row is dimmed whole.
                .foregroundStyle(isDimmed ? Color(nsColor: .disabledControlTextColor) : Color.primary)
        }
        // Stored bindings are left as they are: the row goes quiet, not empty.
        .disabled(isDimmed)
        // Claimed, never released, as a System Settings row is: it stays lit until another row
        // takes it. A row macOS has claims nothing and is not lit, however the claim reached it.
        .onHover { if $0, owner == nil { highlighted = count } }
        // Grown back out to the row: the fill must cover the hairlines either side of it, and the
        // form insets a row's content well inside them.
        .background {
            if highlighted == count, owner == nil { Rectangle().fill(.quinary).padding(-inset) }
            if placement == .rows, owner != nil { tinted }
        }
        .background {
            GeometryReader { slot in
                Color.clear.preference(key: Slots.self, value: [slot.frame(in: .named(Self.space))])
            }
        }
    }

    /// Grown out to the row as the highlight is.
    private var tinted: some View {
        Rectangle().fill(Color.yellow.opacity(WarningSymbol.tint)).padding(-inset)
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

    /// Half the narrowest gap between two rows: any more lights a row into its neighbour, which the
    /// form does not clip. Not `private`, so a test can give it rows of differing heights.
    static func inset(between slots: [CGRect]) -> CGFloat {
        let inOrder = slots.sorted { $0.minY < $1.minY }
        return (zip(inOrder, inOrder.dropFirst()).map { $1.minY - $0.maxY }.min() ?? 0) / 2
    }

    private struct Slots: PreferenceKey {
        static var defaultValue: [CGRect] { [] }
        static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
    }
}
