import struct Recognition.Gesture
import SwiftUI

/// What one gesture is bound to, as the row's trailing half: the picker, whatever the picked
/// entry still needs, and the button that takes it off.
/// The row holds a state the store cannot: between picking *Custom Shortcut…* and pressing keys
/// nothing is bound. A row nobody has set shows no entry, only *Add Action*.
struct ActionRow: View {
    let gesture: Gesture
    let boundActions: BoundActions

    /// The question the row is in the middle of; nil once the store can answer for itself.
    @State private var asking: Asking?

    /// An entry picked and not yet filled in. The count makes each asking a different value, so
    /// picking the entry already in force asks again.
    private struct Asking: Equatable, Hashable {
        let id: String
        let count: Int
    }

    /// No frame around these: each control is as wide as what it holds. A `maxWidth` frame is a
    /// floor too, since in an `HStack` it takes every point offered; ask a ceiling for its ideal
    /// width instead (`fixedSize`).
    var body: some View {
        HStack(spacing: Self.gap) {
            ActionPicker(
                groups: Self.groups(),
                selection: Binding(get: { shown?.id ?? "" }, set: { pick($0) }),
                prompt: Self.adding)
            if let detail = shown?.detail {
                ActionDetail(detail: detail, action: bound, asked: asking != nil) {
                    boundActions[gesture] = $0
                }
                .id(asking)
            }
            if shown != nil { RemoveButton(remove: clear) }
        }
    }

    private static let gap: CGFloat = 8

    private var bound: Action? { boundActions[gesture] }

    private var shown: OfferedActions.Offer? { Self.offer(bound: bound, picking: asking?.id) }

    /// What the row shows: the entry being picked, else what is stored; nil for a row nobody has
    /// set. Not `private`, so a test can reach it. Not chained through `flatMap`: a `@MainActor`
    /// method handed to a plain closure crashes the compiler.
    static func offer(bound: Action?, picking: String?) -> OfferedActions.Offer? {
        if let picking, let picked = OfferedActions.offer(id: picking) { return picked }
        return OfferedActions.offer(for: bound)
    }

    private func pick(_ id: String) {
        guard let offer = OfferedActions.offer(id: id) else { return }
        boundActions[gesture] = Self.action(picking: offer, over: shown, holding: bound)
        asking = offer.detail == nil ? nil : Asking(id: id, count: (asking?.count ?? 0) + 1)
    }

    /// What a pick leaves bound. The entry already in force keeps what it holds: re-picking
    /// *Open an App…* on a row showing *Firefox* asks for the panel back, and binding would
    /// throw the application away.
    static func action(picking picked: OfferedActions.Offer,
                       over shown: OfferedActions.Offer?,
                       holding bound: Action?) -> Action? {
        picked.id == shown?.id ? bound : picked.action
    }

    private func clear() {
        boundActions[gesture] = nil
        asking = nil
    }

    private static func groups() -> [ActionPicker.Group] {
        OfferedActions.groups.map { group in
            ActionPicker.Group(header: group.header, entries: group.offers.map {
                ActionPicker.Entry(id: $0.id, name: $0.name, combination: $0.combination)
            })
        }
    }

    private static let adding = String(
        localized: "Add Action",
        comment: "Shown on a gesture row nothing is bound to. Clicking it opens the list of actions.")

}

/// The button that takes the action off a row, drawn as a text field's clear button: grey, and
/// dim until it is reached for.
private struct RemoveButton: View {
    let remove: () -> Void

    @State private var reaching = false

    var body: some View {
        Button(action: remove) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: Self.size))
                .foregroundStyle(ink)
        }
        .buttonStyle(.plain)
        .onHover { reaching = $0 }
        .animation(.easeOut(duration: Self.brightening), value: reaching)
        .accessibilityLabel(Self.label)
    }

    private var ink: AnyShapeStyle {
        reaching ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary)
    }

    /// Points, not `imageScale`, which resolves against the surrounding font and differs per place.
    private static let size: CGFloat = 14

    private static let brightening: TimeInterval = 0.12

    private static let label = String(
        localized: "Remove Action",
        comment: "VoiceOver, for the X that takes the action back off a gesture row.")
}
