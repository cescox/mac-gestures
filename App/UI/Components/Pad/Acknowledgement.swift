import Foundation
import struct Recognition.Point

extension Pad {
    /// A tap or a click as the pad acknowledges it: its members, where they were, and when it was
    /// heard, which also tells one tap from the next.
    struct Acknowledgement: Equatable {
        let members: [Member]
        let heard: Date

        /// One finger of it: which dot, where it was, and whether the hand has landed again since.
        struct Member: Equatable {
            let id: AnyHashable
            let at: Point
            var givingWay = false
        }

        var ends: Date { heard.addingTimeInterval(Ripple.acknowledgement) }

        func isRunning(at now: Date) -> Bool {
            now < ends
        }
    }

    /// The dots drawn at `now`: the caller's, plus the lifted members of taps still under way, kept
    /// lit where they left until the tap is done. The newest tap wins where two name a dot.
    static func drawn(_ dots: [Dot], acknowledging: [Acknowledgement], at now: Date) -> [Dot] {
        let running = acknowledging.filter { $0.isRunning(at: now) }
        let shown = dots.map { dot in
            let named = { (acknowledgement: Acknowledgement) in
                acknowledgement.members.contains { $0.id == dot.id }
            }
            guard let acknowledgement = running.last(where: named) else { return dot }
            var dot = dot
            dot.light = dot.light.held(until: acknowledgement.ends)
            dot.acknowledging = .tap(at: acknowledgement.heard)
            return dot
        }
        var placed = Set(shown.map(\.id))
        var kept: [Dot] = []
        for acknowledgement in running.reversed() {
            for member in acknowledgement.members where placed.insert(member.id).inserted {
                kept.append(Dot(
                    id: member.id, at: member.at, light: .on,
                    acknowledging: .tap(at: acknowledgement.heard), givingWay: member.givingWay))
            }
        }
        return shown + kept
    }

    /// One ring per member of each tap still under way, where it was.
    static func rings(of acknowledging: [Acknowledgement], at now: Date) -> [Ring] {
        acknowledging.filter { $0.isRunning(at: now) }.flatMap { acknowledgement in
            acknowledgement.members.map { member in
                Ring(id: Ring.ID(tap: acknowledgement.heard, dot: member.id), at: member.at)
            }
        }
    }
}
