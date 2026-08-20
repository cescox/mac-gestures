import AppKit
import Foundation
import Testing
import Frames

@testable import TrackpadSensor

private func reading(
    contact: Int,
    on trackpad: Int? = 1,
    phase: NSTouch.Phase = .began,
    at position: Point = Point(x: 0.5, y: 0.5)
) -> Reading {
    Reading(
        identity: StreamObject(contact),
        device: trackpad.map(StreamObject.init),
        position: position,
        phase: phase,
        size: Size(pointsWide: 442, pointsHigh: 312)
    )
}

@Suite @MainActor struct TrackpadSensorTests {
    // MARK: - Readings become frames

    @Test func nothingTouchingProducesNoFrames() {
        let sensor = TrackpadSensor(report: { _ in })

        #expect(sensor.frames(from: [], at: 0).isEmpty)
    }

    @Test func contactsOnTwoTrackpadsBecomeAFrameEach() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(
            from: [reading(contact: 1, on: 1), reading(contact: 2, on: 2)],
            at: 0
        )

        #expect(frames.count == 2)
        #expect(frames.map(\.contacts.count) == [1, 1])
        #expect(frames[0].trackpad != frames[1].trackpad)
    }

    @Test func contactsOnOneTrackpadShareAFrame() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(
            from: [reading(contact: 1, on: 9), reading(contact: 2, on: 9)],
            at: 0
        )

        #expect(frames.count == 1)
        #expect(frames.first?.contacts.count == 2)
    }

    /// A contact dropped in the sensor would read downstream as a trackpad delivering nothing.
    @Test func aContactReportingNoTrackpadIsStillReported() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(from: [reading(contact: 1, on: nil)], at: 0)

        #expect(frames.count == 1)
        #expect(frames.first?.contacts.count == 1)
    }

    @Test func contactsReportingNoTrackpadShareOneFrame() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(
            from: [reading(contact: 1, on: nil), reading(contact: 2, on: nil)],
            at: 0
        )

        #expect(frames.count == 1)
        #expect(frames.first?.contacts.count == 2)
    }

    /// The readings arrive in a set's order, which changes between frames holding the same
    /// contacts: passed on, it would report a change that never happened.
    @Test func contactsReadInAnyOrderArriveInNumberOrder() {
        let sensor = TrackpadSensor(report: { _ in })

        _ = sensor.frames(from: [reading(contact: 1), reading(contact: 2)], at: 0)
        let frames = sensor.frames(from: [reading(contact: 2), reading(contact: 1)], at: 1)

        #expect(frames.first?.contacts.map(\.number.value) == [1, 2])
    }

    @Test func aTrackpadKeepsItsNumberAcrossFrames() {
        let sensor = TrackpadSensor(report: { _ in })

        let first = sensor.frames(from: [reading(contact: 1, on: 7)], at: 0)
        let second = sensor.frames(from: [reading(contact: 2, on: 7)], at: 1)

        #expect(first.first?.trackpad == second.first?.trackpad)
    }

    // MARK: - Down, and lifted

    @Test func aTouchStillOnTheGlassReadsAsDown() {
        let sensor = TrackpadSensor(report: { _ in })

        for phase in [NSTouch.Phase.began, .moved, .stationary] {
            let frames = sensor.frames(from: [reading(contact: 1, phase: phase)], at: 0)
            #expect(frames.first?.contacts.first?.phase == .down)
        }
    }

    @Test func aTouchOffTheGlassReadsAsLifted() {
        let sensor = TrackpadSensor(report: { _ in })

        for phase in [NSTouch.Phase.ended, .cancelled] {
            let frames = sensor.frames(from: [reading(contact: 1, phase: phase)], at: 0)
            #expect(frames.first?.contacts.first?.phase == .lifted)
        }
    }

    /// A cancelled touch can be the first thing reported for a contact, so a lift may arrive for a
    /// number nothing saw land.
    @Test func aContactCanBeReportedLiftedWithoutEverBeingReportedDown() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(from: [reading(contact: 1, phase: .cancelled)], at: 0)

        #expect(frames.first?.contacts.first?.phase == .lifted)
    }

    @Test func aLiftIsReportedUnderTheNumberTheContactLandedWith() {
        let sensor = TrackpadSensor(report: { _ in })

        let landed = sensor.frames(from: [reading(contact: 1, phase: .began)], at: 0)
        let lifted = sensor.frames(from: [reading(contact: 1, phase: .ended)], at: 1)

        #expect(landed.first?.contacts.first?.number == lifted.first?.contacts.first?.number)
    }

    /// Keyed on identity, never on position: a contact that lifts and lands again is a new
    /// contact.
    @Test func aContactThatLandsAgainAfterLiftingReadsAsNew() {
        let sensor = TrackpadSensor(report: { _ in })

        let landed = sensor.frames(from: [reading(contact: 1, phase: .began)], at: 0)
        _ = sensor.frames(from: [reading(contact: 1, phase: .ended)], at: 1)
        let again = sensor.frames(from: [reading(contact: 1, phase: .began)], at: 2)

        #expect(again.first?.contacts.first?.number != landed.first?.contacts.first?.number)
    }

    // MARK: - What a departure forgets

    /// A returning trackpad must not wear the number it had: by then it may stand for different
    /// hardware.
    @Test func aTrackpadSeenAgainAfterADepartureIsNumberedAfresh() {
        let sensor = TrackpadSensor(report: { _ in })
        let before = sensor.frames(from: [reading(contact: 1, on: 5)], at: 0)

        sensor.forgetTrackpads()
        let after = sensor.frames(from: [reading(contact: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad != after.first?.trackpad)
    }

    @Test func forgettingTrackpadsForgetsTheirContactsToo() {
        let sensor = TrackpadSensor(report: { _ in })
        let landed = sensor.frames(from: [reading(contact: 1, on: 5)], at: 0)

        sensor.forgetTrackpads()
        let again = sensor.frames(from: [reading(contact: 1, on: 5)], at: 1)

        #expect(landed.first?.contacts.first?.number != again.first?.contacts.first?.number)
    }

    @Test func forgettingTrackpadsIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _ in }, notice: { notices.append($0) })

        sensor.forgetTrackpads()

        #expect(notices == [.trackpadsForgotten])
    }

    // MARK: - A gap in the stream

    /// A lift during the gap was never reported, so the number would stand for a finger long gone.
    @Test func aGapInTheStreamForgetsEveryContact() {
        let sensor = TrackpadSensor(report: { _ in })
        let landed = sensor.frames(from: [reading(contact: 1)], at: 0)

        sensor.resume()
        let again = sensor.frames(from: [reading(contact: 1)], at: 1)

        #expect(landed.first?.contacts.first?.number != again.first?.contacts.first?.number)
    }

    @Test func aGapInTheStreamLeavesTrackpadNumbersAlone() {
        let sensor = TrackpadSensor(report: { _ in })
        let before = sensor.frames(from: [reading(contact: 1, on: 5)], at: 0)

        sensor.resume()
        let after = sensor.frames(from: [reading(contact: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad == after.first?.trackpad)
    }

    // MARK: - Stopping, which the caller asked for

    /// Stopping is a gap like any other: a contact down when the tap dies never reports its lift.
    @Test func stoppingForgetsEveryContact() {
        let sensor = TrackpadSensor(report: { _ in })
        let landed = sensor.frames(from: [reading(contact: 1)], at: 0)

        sensor.stop()
        let again = sensor.frames(from: [reading(contact: 1)], at: 1)

        #expect(landed.first?.contacts.first?.number != again.first?.contacts.first?.number)
    }

    /// Nothing watches the registry while stopped, so a trackpad that left and returned would come
    /// back under a number never dropped.
    @Test func stoppingForgetsTrackpadNumbersToo() {
        let sensor = TrackpadSensor(report: { _ in })
        let before = sensor.frames(from: [reading(contact: 1, on: 5)], at: 0)

        sensor.stop()
        let after = sensor.frames(from: [reading(contact: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad != after.first?.trackpad)
    }

    /// Unannounced, every caller of `stop` owes a second rule beside the call.
    @Test func stoppingIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _ in }, notice: { notices.append($0) })

        sensor.stop()

        #expect(notices == [.trackpadsForgotten])
    }

    // MARK: - What a frame carries with it

    @Test func aFrameCarriesTheTimeItWasGiven() {
        let sensor = TrackpadSensor(report: { _ in })

        #expect(sensor.frames(from: [reading(contact: 1)], at: 12.5).first?.time == 12.5)
    }

    @Test func aFrameCarriesTheTrackpadSizeTheTouchReported() {
        let sensor = TrackpadSensor(report: { _ in })

        let frames = sensor.frames(from: [reading(contact: 1)], at: 0)

        #expect(abs((frames.first?.size.width ?? 0) - 442 * 25.4 / 72) < 1e-9)
    }
}
