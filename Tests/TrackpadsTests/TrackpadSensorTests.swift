import AppKit
import Foundation
import Testing
import Recognition

@testable import Trackpads

private func reading(
    touch: Int,
    on trackpad: Int? = 1,
    phase: NSTouch.Phase = .began,
    at position: Point = Point(x: 0.5, y: 0.5)
) -> Reading {
    Reading(
        identity: StreamObject(touch),
        device: trackpad.map(StreamObject.init),
        position: position,
        phase: phase,
        size: Size(pointsWide: 442, pointsHigh: 312)
    )
}

@Suite @MainActor struct TrackpadSensorTests {
    // MARK: - Readings become samples

    @Test func nothingTouchingProducesNoSamples() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        #expect(sensor.samples(from: [], at: 0).isEmpty)
    }

    @Test func touchesOnTwoTrackpadsCarryDifferentTrackpadNumbers() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let samples = sensor.samples(
            from: [reading(touch: 1, on: 1), reading(touch: 2, on: 2)], at: 0
        )

        #expect(samples.count == 2)
        #expect(samples[0].trackpad != samples[1].trackpad)
    }

    @Test func touchesOnOneTrackpadCarryTheSameTrackpadNumber() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let samples = sensor.samples(
            from: [reading(touch: 1, on: 3), reading(touch: 2, on: 3)], at: 0
        )

        #expect(samples[0].trackpad == samples[1].trackpad)
    }

    /// Discarded, they would read downstream as a trackpad that delivers nothing.
    @Test func aTouchReportingNoTrackpadIsStillReported() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        #expect(sensor.samples(from: [reading(touch: 1, on: nil)], at: 0).count == 1)
    }

    @Test func touchesReportingNoTrackpadShareOneStandIn() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let samples = sensor.samples(
            from: [reading(touch: 1, on: nil), reading(touch: 2, on: nil)], at: 0
        )

        #expect(samples[0].trackpad == samples[1].trackpad)
    }

    @Test func aTrackpadKeepsItsNumberAcrossEvents() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let first = sensor.samples(from: [reading(touch: 1, on: 7)], at: 0)
        let second = sensor.samples(from: [reading(touch: 2, on: 7)], at: 1)

        #expect(first.first?.trackpad == second.first?.trackpad)
    }

    // MARK: - What a phase collapses to

    @Test func aTouchStillOnTheGlassReadsAsDown() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        for phase in [NSTouch.Phase.began, .moved, .stationary] {
            let samples = sensor.samples(from: [reading(touch: 1, phase: phase)], at: 0)
            #expect(samples.first?.phase == .down)
        }
    }

    @Test func aTouchOffTheGlassReadsAsLifted() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        for phase in [NSTouch.Phase.ended, .cancelled] {
            let samples = sensor.samples(from: [reading(touch: 1, phase: phase)], at: 0)
            #expect(samples.first?.phase == .lifted)
        }
    }

    @Test func aTouchCanBeReportedLiftedWithoutEverBeingReportedDown() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        #expect(sensor.samples(from: [reading(touch: 1, phase: .cancelled)], at: 0).first?.phase == .lifted)
    }

    // MARK: - Where a touch is

    /// Converted to millimetres once, here: the stream's normalised positions are not a metric
    /// space.
    @Test func aSamplesPositionIsInMillimetres() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let samples = sensor.samples(
            from: [reading(touch: 1, at: Point(x: 0.5, y: 0.5))], at: 0
        )

        // Half of what the reading reported, at 72 dpi, in millimetres.
        let halfWidth: Double = 442 * 25.4 / 72 / 2
        let halfHeight: Double = 312 * 25.4 / 72 / 2
        #expect(abs((samples.first?.position.x ?? 0) - halfWidth) < 1e-9)
        #expect(abs((samples.first?.position.y ?? 0) - halfHeight) < 1e-9)
    }

    @Test func aSampleCarriesTheSizeOfTheTrackpadItWasReportedOn() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let reported = reading(touch: 1)
        let samples = sensor.samples(from: [reported], at: 0)

        #expect(samples.first?.size == reported.size)
    }

    /// Kept because nothing downstream can ask: a `TrackpadNumber` never joins the registry's
    /// `Trackpad`.
    @Test func theSensorRemembersHowBigEachTrackpadIs() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let samples = sensor.samples(from: [reading(touch: 1, on: 4)], at: 0)
        let trackpad = samples.first?.trackpad

        let width: Double = 442 * 25.4 / 72
        #expect(abs((sensor.sizes[trackpad!]?.width ?? 0) - width) < 1e-9)
    }

    // MARK: - A touch across the lift it never made

    /// A trackpad ends and re-begins a touch while the finger stays; `NSTouch` carries one identity
    /// across both.
    @Test func aTouchThatLandsAgainAfterLiftingIsTheSameTouch() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let landed = sensor.samples(from: [reading(touch: 1, phase: .began)], at: 0)
        _ = sensor.samples(from: [reading(touch: 1, phase: .ended)], at: 1)
        let again = sensor.samples(from: [reading(touch: 1, phase: .began)], at: 2)

        #expect(again.first?.touch == landed.first?.touch)
    }

    /// Forgetting must sit above the gaps within one touch and below the stream's reuse of an
    /// identity.
    @Test func aTouchUnmentionedForLongEnoughIsNumberedAfresh() {
        let sensor = TrackpadSensor(report: { _, _, _ in })

        let landed = sensor.samples(from: [reading(touch: 1, phase: .began)], at: 0)
        _ = sensor.samples(from: [reading(touch: 1, phase: .ended)], at: 1)
        let again = sensor.samples(from: [reading(touch: 1, phase: .began)], at: 5)

        #expect(again.first?.touch != landed.first?.touch)
    }

    // MARK: - What a departure forgets

    /// A forgotten trackpad must not return under its old number: it may now stand for other
    /// hardware.
    @Test func aTrackpadSeenAgainAfterADepartureIsNumberedAfresh() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let before = sensor.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sensor.forgetTrackpads()
        let after = sensor.samples(from: [reading(touch: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad != after.first?.trackpad)
    }

    /// A touch on a departing trackpad never reports its lift, so its number must leave with it.
    @Test func forgettingTrackpadsForgetsTheirTouchesToo() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let landed = sensor.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sensor.forgetTrackpads()
        let again = sensor.samples(from: [reading(touch: 1, on: 5)], at: 1)

        #expect(landed.first?.touch != again.first?.touch)
    }

    @Test func forgettingTrackpadsForgetsTheirSizes() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        _ = sensor.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sensor.forgetTrackpads()

        #expect(sensor.sizes.isEmpty)
    }

    @Test func forgettingTrackpadsIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.forgetTrackpads()

        #expect(notices == [.trackpadsForgotten])
    }

    // MARK: - A gap in the stream

    /// A lift during the gap was never reported, so the number would stand for a gone finger.
    @Test func aGapInTheStreamForgetsEveryTouch() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let landed = sensor.samples(from: [reading(touch: 1)], at: 0)

        sensor.resume()
        let again = sensor.samples(from: [reading(touch: 1)], at: 1)

        #expect(landed.first?.touch != again.first?.touch)
    }

    @Test func aGapInTheStreamLeavesTrackpadNumbersAlone() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let before = sensor.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sensor.resume()
        let after = sensor.samples(from: [reading(touch: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad == after.first?.trackpad)
    }

    // MARK: - Stopping, which the caller asked for

    /// A touch on the glass when the tap dies never reports its lift.
    @Test func stoppingForgetsEveryTouch() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let landed = sensor.samples(from: [reading(touch: 1)], at: 0)

        sensor.stop()
        let again = sensor.samples(from: [reading(touch: 1)], at: 1)

        #expect(landed.first?.touch != again.first?.touch)
    }

    /// Nothing watches the registry while stopped, so a trackpad that left and returned would come
    /// back under a number never dropped.
    @Test func stoppingForgetsTrackpadNumbersToo() {
        let sensor = TrackpadSensor(report: { _, _, _ in })
        let before = sensor.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sensor.stop()
        let after = sensor.samples(from: [reading(touch: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad != after.first?.trackpad)
    }

    /// Unannounced, every caller of `stop` owes a second rule beside the call.
    @Test func stoppingIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.stop()

        #expect(notices == [.trackpadsForgotten])
    }
}
