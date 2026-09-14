// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// A gesture page: the pad performing this page's gesture on a loop, and the tap counts offered,
/// as rows an action is bound on. The pad follows the row the pointer is on, and stays pinned.
/// While macOS is using the page's taps itself, its rows go dim and inert; bindings stay stored.
struct GesturePage: View {
    let fingers: Int
    let multiTapInterval: TimeInterval
    let boundActions: BoundActions
    let systemGestures: SystemGestures

    /// Kept when the pointer leaves, so the pad goes on performing what was last asked about.
    @State private var highlighted: Int?

    /// The person's Shortcuts by name, or nil until read. Read once per page, so the rows and the
    /// pop-up cannot disagree; the child `shortcuts` process inherits the sandbox, with no
    /// entitlement.
    @State private var shortcuts: [String]?

    private static let atRest = 1

    /// The row the pointer last reached, unless macOS uses that gesture: such a row is inert, so
    /// the pad rests. The claim is kept for when the setting is turned off.
    private var performed: Int {
        guard let highlighted,
              systemGestures.owner(of: Gesture(fingers: fingers, taps: highlighted)) == nil
        else { return Self.atRest }
        return highlighted
    }

    private static func performance(fingers: Int, taps: Int) -> String {
        String(
            localized: "\(Page.gesture(fingers: fingers).title), \(Taps.label(taps))",
            comment: """
                What VoiceOver reads for the pad demonstrating a gesture, as "Three Fingers, 2 \
                Taps". The page's title for the finger count, then the tap count being performed. \
                Never drawn on screen: it is the drawing put into words.
                """
        )
    }

    var body: some View {
        PageLayout {
            DemoPad(
                gesture: Gesture(fingers: fingers, taps: performed),
                multiTapInterval: multiTapInterval)
                // Said, never drawn: nothing on screen labels the hand, so this gives the same fact
                // to a screen reader.
                .accessibilityElement()
                .accessibilityLabel(Self.performance(fingers: fingers, taps: performed))
                // A name is not enough: an element with no role reads as unknown, which Apple's
                // audit reports.
                .accessibilityAddTraits(.isImage)
                // A handle for whoever drives the window, since the name changes with the row. Safe
                // only because the pad has no descendants: an identifier renames every descendant
                // leaf.
                .accessibilityIdentifier("demoPad")
        } content: {
            TapActions(fingers: fingers, boundActions: boundActions, shortcuts: shortcuts,
                       systemGestures: systemGestures, highlighted: $highlighted)
        }
        .task { shortcuts = await Task.detached { Posting.shortcutNames() }.value }
    }
}
