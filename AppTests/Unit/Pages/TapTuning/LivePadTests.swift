import Foundation
import Frames
import Testing
@testable import Recogniser

/// The live producer's membership machine, driven a draw at a time: not the drawing, but the
/// decision behind it. Membership is concluded once and never revisited, and which ending a dot
/// gets turns on a comparison against one frame's worth of time.
@MainActor
@Suite struct LivePadTests {
    /// A contact the engine never called a candidate never lights, and cannot later: the dot must
    /// not fade from a colour it never had.
    @Test func aContactNeverOfferedAsACandidateStaysOut() {
        let producer = Producer()
        let contact = ContactNumber(value: 1)
        producer.ingest(frame(with: [contact: .down]))

        #expect(isOut(producer.moment(at: Date(), candidates: [:]).dots.first?.membership))

        let later = producer.moment(at: Date(), candidates: [contact: Date().addingTimeInterval(1)])
        #expect(isOut(later.dots.first?.membership))
    }

    /// A candidate whose cohort resolved is done: a number reappearing in `candidates` is the
    /// engine talking about a cohort this contact is not in.
    @Test func aMembershipThatEndedDoesNotResume() {
        let producer = Producer()
        let contact = ContactNumber(value: 1)
        producer.ingest(frame(with: [contact: .down]))

        let opened = Date()
        _ = producer.moment(at: opened, candidates: [contact: opened.addingTimeInterval(0.5)])
        // Gone well before its window would have closed: a lift ended it.
        _ = producer.moment(at: opened.addingTimeInterval(0.01), candidates: [:])

        let after = producer.moment(
            at: opened.addingTimeInterval(0.02),
            candidates: [contact: opened.addingTimeInterval(1)]
        )
        #expect(isEnded(after.dots.first?.membership))
    }

    /// A membership still open when the pad last drew has been fading toward its deadline on
    /// screen; ending it as a lift would replay the fade from full colour. An ending within a frame
    /// of the deadline is read as the deadline arriving.
    @Test func aClosingWindowEndsAContactDifferentlyFromALift() {
        let closing = producerWithACandidate(closingIn: 0.001)
        #expect(isOut(closing.producer.moment(at: closing.opened, candidates: [:]).dots.first?.membership))

        let lifted = producerWithACandidate(closingIn: 0.5)
        #expect(isEnded(lifted.producer.moment(at: lifted.opened, candidates: [:]).dots.first?.membership))
    }

    /// A cohort is judged only once every member has lifted, and fingers rarely leave on the same
    /// frame, so pruning a contact at its lift would drop the early leavers.
    @Test func aContactIsStillDrawnAfterItLifts() {
        let producer = Producer()
        let contact = ContactNumber(value: 1)
        producer.ingest(frame(with: [contact: .down]))
        producer.ingest(frame(with: [contact: .lifted]))

        let dots = producer.moment(at: Date(), candidates: [:]).dots
        #expect(dots.count == 1)
        if case .lifted = dots.first?.presence {} else {
            Issue.record("a lifted contact should draw as lifted, not \(String(describing: dots.first?.presence))")
        }
    }

    /// Positions come from where each dot was last drawn, so a frame is drawn between landing and
    /// lift: otherwise the freeze picks a spot the screen never painted.
    @Test func anAcceptedTapMarksEveryMemberIncludingTheFirstToLift() {
        let producer = Producer()
        let members = (1...5).map(ContactNumber.init(value:))

        producer.ingest(frame(with: Dictionary(uniqueKeysWithValues: members.map { ($0, .down) })))
        _ = producer.moment(at: Date(), candidates: [:])
        // One at a time, in the order fingers actually leave.
        for member in members { producer.ingest(frame(with: [member: .lifted])) }
        producer.ingest(tapAccepted(by: members))

        let taps = producer.moment(at: Date(), candidates: [:]).taps
        #expect(taps.count == 1)
        #expect(taps.first?.positions.count == members.count)
    }

    // MARK: -

    /// An accepted tap built through the engine's own type, so the producer gets the shape it
    /// really receives. Only `members` decides which dots the tap marks.
    private func tapAccepted(by members: [ContactNumber]) -> Recognition {
        Recognition(
            outcome: .tapAccepted(
                CohortMetrics(
                    fingers: members.count, maxTravel: Millimetres(1),
                    liftSpread: 0.02, duration: 0.06, span: Millimetres(60)
                ),
                members: members
            ),
            time: 0
        )
    }

    /// A producer with one contact already concluded a candidate, and the instant its window
    /// opened.
    private func producerWithACandidate(closingIn closes: TimeInterval) -> (producer: Producer, opened: Date) {
        let producer = Producer()
        let contact = ContactNumber(value: 1)
        producer.ingest(frame(with: [contact: .down]))
        let opened = Date()
        _ = producer.moment(at: opened, candidates: [contact: opened.addingTimeInterval(closes)])
        return (producer, opened)
    }

    private func frame(with contacts: [ContactNumber: Contact.Phase]) -> Frame {
        Frame(
            trackpad: TrackpadNumber(value: 1),
            size: Size(millimetresWide: 156, high: 110),
            time: 0,
            contacts: contacts.map { Contact(number: $0.key, position: Point(x: 0.5, y: 0.5), phase: $0.value) }
        )
    }

    private func isOut(_ membership: Pad.Moment.Dot.Membership?) -> Bool {
        if case .out = membership { true } else { false }
    }

    private func isEnded(_ membership: Pad.Moment.Dot.Membership?) -> Bool {
        if case .ended = membership { true } else { false }
    }
}
