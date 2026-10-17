import Foundation
import Recognition
import Testing

/// What the pad draws for a tap or a click it is handed, and for how long.
@Suite @MainActor struct AcknowledgementTests {
    private static func tap(at heard: Date) -> Pad.Acknowledgement {
        Pad.Acknowledgement(
            members: (0..<3).map {
                Pad.Acknowledgement.Member(id: 1 + $0, at: Point(x: 0.2 + 0.2 * Double($0), y: 0.5))
            },
            heard: heard)
    }

    @Test func aLiftedMemberKeepsItsDotWhereItLeft() {
        let heard = Date()
        let tap = Self.tap(at: heard)

        let drawn = Pad.drawn([], acknowledging: [tap], at: heard)

        #expect(drawn.map(\.id) == tap.members.map(\.id))
        #expect(drawn.map(\.at) == tap.members.map(\.at))
        #expect(drawn.allSatisfy { $0.acknowledging == .tap(at: heard) && $0.light == .on })
    }

    /// A click's fingers are usually still down when it is heard.
    @Test func aMemberStillOnTheGlassSquashesWhereItIs() {
        let heard = Date()
        let tap = Self.tap(at: heard)
        let stillDown = Pad.Dot(id: 1, at: Point(x: 0.7, y: 0.7), light: .out)

        let drawn = Pad.drawn([stillDown], acknowledging: [tap], at: heard)

        let rung = drawn.first { $0.id == AnyHashable(1) }
        #expect(drawn.count == 3)
        #expect(rung?.at == stillDown.at)
        #expect(rung?.acknowledging == .tap(at: heard))
        #expect(rung?.light == .until(tap.ends))
    }

    @Test func whereTwoTapsNameADotItAcknowledgesTheNewer() {
        let first = Date()
        let second = first.addingTimeInterval(0.1)
        let older = Pad.Acknowledgement(
            members: [Pad.Acknowledgement.Member(id: 1, at: Point(x: 0.2, y: 0.5))], heard: first)
        let newer = Pad.Acknowledgement(
            members: [Pad.Acknowledgement.Member(id: 1, at: Point(x: 0.6, y: 0.5))], heard: second)
        let stillDown = Pad.Dot(id: 1, at: Point(x: 0.7, y: 0.7), light: .out)

        let kept = Pad.drawn([], acknowledging: [older, newer], at: second)
        let handed = Pad.drawn([stillDown], acknowledging: [older, newer], at: second)

        #expect(kept.map(\.at) == [newer.members[0].at])
        #expect(kept.map(\.acknowledging) == [.tap(at: second)])
        #expect(handed.map(\.acknowledging) == [.tap(at: second)])
        #expect(handed.map(\.light) == [.until(newer.ends)])
    }

    /// A dot giving way fades as the new finger arrives; it is not pulled out from under its own
    /// fade.
    @Test func aDotGivingWayIsStillDrawnUntilItWouldHaveLeft() {
        let heard = Date()
        let tap = Pad.Acknowledgement(
            members: Self.tap(at: heard).members.map { var member = $0; member.givingWay = true; return member },
            heard: heard)

        let atFirst = Pad.drawn([], acknowledging: [tap], at: heard)
        let justBefore = Pad.drawn([], acknowledging: [tap], at: tap.ends.addingTimeInterval(-0.001))
        let atTheEnd = Pad.drawn([], acknowledging: [tap], at: tap.ends)

        #expect(atFirst.count == 3)
        #expect(atFirst.allSatisfy { $0.givingWay })
        #expect(justBefore.count == 3)
        #expect(justBefore.allSatisfy { $0.givingWay })
        #expect(atTheEnd.isEmpty)
    }

    /// The pad draws the ring, not the dot, so it neither follows a moving finger nor vanishes with
    /// a lifted one.
    @Test func eachMemberShedsARingWhereItWas() {
        let heard = Date()
        let tap = Self.tap(at: heard)

        #expect(Pad.rings(of: [tap], at: heard).map(\.at) == tap.members.map(\.at))
    }

    @Test func aNewerTapLeavesTheOlderRingsToFinish() {
        let first = Date()
        let second = first.addingTimeInterval(0.1)

        #expect(Pad.rings(of: [Self.tap(at: first), Self.tap(at: second)], at: second).count == 6)
    }

    @Test func aTapIsAcknowledgedForItsRippleAndNoLonger() {
        let heard = Date()
        let tap = Self.tap(at: heard)
        let stillDown = Pad.Dot(id: 1, at: Point(x: 0.7, y: 0.7), light: .out)

        #expect(Pad.drawn([stillDown], acknowledging: [tap], at: tap.ends).map(\.acknowledging) == [nil])
        #expect(Pad.rings(of: [tap], at: tap.ends).isEmpty)
    }
}
