// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import SwiftUI

/// A gesture page: the pad with this page's fingers on it, and two boxes of rows an action is bound
/// on, the taps then the swipes. The pad follows the row the pointer is on, resting until one is
/// reached; it is pinned and the rows scroll under it.
struct GesturePage: View {
    let fingers: Int

    @Environment(SettingsStore.self) private var settingsStore

    @Environment(Selection.self) private var selection

    /// Kept when the pointer leaves, so the pad goes on performing what was last asked about.
    @State private var highlighted: Gesture?

    /// Measured once for the page: the form pads rows alike.
    @State private var slots: [CGRect] = []

    /// The pad is held still and empty while a sheet is open: the sheet has a pad of its own.
    @State private var isSheetOpen = false

    /// Nil until read or if unreadable. One read per page, not per row.
    @State private var shortcuts: [String]?

    var body: some View {
        PageLayout {
            DemoPad(
                fingers: fingers, performing: highlighted,
                multiTapInterval: settingsStore.settings.thresholds.multiTapInterval,
                isPaused: isSheetOpen)
        } content: {
            // One form for both boxes, so spacing, titles and footers are the grouped form's own.
            Form {
                ForEach(OfferedGestures.boxes(fingers: fingers), id: \.kind) { box in
                    section(box)
                }
            }
            .boxed()
            .environment(\.shortcuts, shortcuts)
            .coordinateSpace(.named(Self.rows))
            .onPreferenceChange(Slots.self) { slots = $0 }
            .onPreferenceChange(SheetOpen.self) { isSheetOpen = $0 }
        }
        .readingShortcuts(into: $shortcuts)
    }

    // MARK: - A box, as a section of the form

    /// One box, the taps or the swipes, as a section: a title, one row per gesture the catalogue
    /// offers, and a footer where it has left rows out. A row it leaves out is not shown, never
    /// dimmed; its binding stays stored and the footer says where the switch is.
    private func section(_ box: OfferedGestures.Box) -> some View {
        let shown = box.shown(isMultiTapOn: settingsStore.settings.thresholds.isMultiTapOn)
        let inset = Self.inset(rows: slots)
        return Section {
            ForEach(shown, id: \.self) { gesture in
                GestureRow(gesture: gesture, highlighted: $highlighted, inset: inset)
            }
        } header: {
            Text(Self.title(box.kind))
        } footer: {
            if shown.count < box.gestures.count {
                multiTapOff
            }
        }
    }

    private static func title(_ kind: Gesture.Kind) -> String {
        switch kind {
        case .taps:
            String(
                localized: "Taps",
                comment: """
                    Heading of the box of tap rows on a gesture page, above the rows a tap of that \
                    many fingers is bound on.
                    """)
        case .swipe:
            String(
                localized: "Swipes",
                comment: """
                    Heading of the box of swipe rows on a gesture page, above the four directions \
                    a swipe of that many fingers is bound on.
                    """)
        }
    }

    /// One `Text` with the link inside, so it wraps and reads as one sentence.
    private var multiTapOff: some View {
        Text(
            "Multiple taps are off. Turn them on in [Tuning](tuning).",
            comment: """
                Under the box of tap rows on a gesture page while the Multiple taps switch on \
                Tuning is off, when only the Single tap row is shown. The words in square brackets \
                are the link that opens the Tuning page and must match its sidebar title; the \
                part in round brackets is not shown and must stay as it is.
                """
        )
        // The footer has one link, so any URL means Tuning.
        .environment(\.openURL, OpenURLAction { _ in
            selection.page = .utility(.tuning)
            return .handled
        })
    }

    // MARK: - How far a fill grows past a row

    static let rows = "rows"

    struct Slots: PreferenceKey {
        static var defaultValue: [CGRect] { [] }
        static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
    }

    struct SheetOpen: PreferenceKey {
        static var defaultValue: Bool { false }
        static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
    }

    /// Half the narrowest gap between two rows: a larger inset would light a row into its
    /// neighbour, which the form does not clip. Zero with fewer than two rows, redrawn with the
    /// layout.
    static func inset(rows: [CGRect]) -> CGFloat {
        let inOrder = rows.sorted { $0.minY < $1.minY }
        return zip(inOrder, inOrder.dropFirst()).map { ($1.minY - $0.maxY) / 2 }.min() ?? 0
    }
}

extension EnvironmentValues {
    /// The person's Shortcuts by name, or nil while unread or unreadable. Nil is the default so a
    /// control nobody set it for reads as not knowing, not as an empty library.
    @Entry var shortcuts: [String]?
}

extension View {
    /// Reads the person's Shortcuts as the view appears, or nil where unreadable. Off the main
    /// actor: a child process reads the library, inheriting the sandbox with no entitlement or
    /// prompt.
    func readingShortcuts(into shortcuts: Binding<[String]?>) -> some View {
        task { shortcuts.wrappedValue = await Task.detached { Posting.shortcutNames() }.value }
    }
}
