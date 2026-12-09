import SwiftUI

/// A dot's light and how it dies. `Light` is the value and its timing, `Lit` plays it on a dot.
extension Pad.Dot {
    /// A dot's light: out, on for as long as the dot is there, or on until an instant the caller
    /// knows, the close of the window its stroke can still tap in. Handed the instant, the pad puts
    /// the light out itself, so no caller keeps a clock; handed the same instant again, it waits
    /// for it again.
    enum Light: Equatable {
        case out
        case on
        case until(Date)

        /// How long the light takes to die: far quicker than `departure`, so the flip stays
        /// information.
        static let dim: TimeInterval = 0.20
        static let dimming = Animation.easeInOut(duration: dim)

        /// How long a hand that swiped stays lit from its crossing.
        static let afterASwipe: TimeInterval = 0.4

        func held(until end: Date) -> Self {
            switch self {
            case .on: .on
            case let .until(closes) where closes > end: .until(closes)
            case .out, .until: .until(end)
            }
        }

        /// When a light that lasts until `closes` starts dying. Half the fade runs before the
        /// window shuts and half after, so the dot is midway to grey just as taps stop being
        /// accepted.
        static func dimStarts(before closes: Date) -> Date {
            closes.addingTimeInterval(-dim / 2)
        }

        /// Whether the light is on at `now`, before any fade.
        func isOn(at now: Date) -> Bool {
            switch self {
            case .on: true
            case .out: false
            case let .until(closes): now < Self.dimStarts(before: closes)
            }
        }
    }

    /// The dot lit by its light: hands the content whether the light is on now, and puts it out on
    /// time. Sleeps until half a fade before the end, then dims; a delayed colour animation armed
    /// again before it started does not hold the colour it was leaving, a sleep does.
    struct Lit<Content: View>: View {
        let light: Light
        @ViewBuilder let content: (_ lit: Bool) -> Content

        @State private var lit: Bool

        /// Born with the light it has now, so a dot that lands guarded never flashes the accent.
        init(by light: Light, @ViewBuilder content: @escaping (_ lit: Bool) -> Content) {
            self.light = light
            self.content = content
            _lit = State(initialValue: light.isOn(at: .now))
        }

        var body: some View {
            content(lit)
                .task(id: light) {
                    switch light {
                    case .on:
                        withAnimation(Light.dimming) { lit = true }
                    case .out:
                        withAnimation(Light.dimming) { lit = false }
                    case .until(let closes):
                        let wait = Light.dimStarts(before: closes).timeIntervalSinceNow
                        if wait > 0 {
                            withAnimation(Light.dimming) { lit = true }
                            try? await Task.sleep(for: .seconds(wait))
                            if Task.isCancelled { return }
                        }
                        withAnimation(Light.dimming) { lit = false }
                    }
                }
        }
    }
}
