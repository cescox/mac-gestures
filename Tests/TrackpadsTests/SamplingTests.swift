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

/// The step from readings to samples, fed readings by hand: no sensor, no tap. What it forgets is
/// asserted through what the next reading answers.
@Suite struct SamplingTests {
    // MARK: - Readings become samples

    @Test func nothingTouchingProducesNoSamples() {
        var sampling = Sampling()

        #expect(sampling.samples(from: [], at: 0).isEmpty)
    }

    @Test func touchesOnTwoTrackpadsCarryDifferentTrackpadNumbers() {
        var sampling = Sampling()

        let samples = sampling.samples(
            from: [reading(touch: 1, on: 1), reading(touch: 2, on: 2)], at: 0
        )

        #expect(samples.count == 2)
        #expect(samples[0].trackpad != samples[1].trackpad)
    }

    @Test func touchesOnOneTrackpadCarryTheSameTrackpadNumber() {
        var sampling = Sampling()

        let samples = sampling.samples(
            from: [reading(touch: 1, on: 3), reading(touch: 2, on: 3)], at: 0
        )

        #expect(samples[0].trackpad == samples[1].trackpad)
    }

    /// Discarded, they would read downstream as a trackpad that delivers nothing.
    @Test func aTouchReportingNoTrackpadIsStillReported() {
        var sampling = Sampling()

        #expect(sampling.samples(from: [reading(touch: 1, on: nil)], at: 0).count == 1)
    }

    @Test func touchesReportingNoTrackpadShareOneStandIn() {
        var sampling = Sampling()

        let samples = sampling.samples(
            from: [reading(touch: 1, on: nil), reading(touch: 2, on: nil)], at: 0
        )

        #expect(samples[0].trackpad == samples[1].trackpad)
    }

    @Test func aTrackpadKeepsItsNumberAcrossEvents() {
        var sampling = Sampling()

        let first = sampling.samples(from: [reading(touch: 1, on: 7)], at: 0)
        let second = sampling.samples(from: [reading(touch: 2, on: 7)], at: 1)

        #expect(first.first?.trackpad == second.first?.trackpad)
    }

    // MARK: - What a phase collapses to

    @Test func aTouchStillOnTheGlassReadsAsDown() {
        var sampling = Sampling()

        for phase in [NSTouch.Phase.began, .moved, .stationary] {
            let samples = sampling.samples(from: [reading(touch: 1, phase: phase)], at: 0)
            #expect(samples.first?.phase == .down)
        }
    }

    @Test func aTouchOffTheGlassReadsAsLifted() {
        var sampling = Sampling()

        for phase in [NSTouch.Phase.ended, .cancelled] {
            let samples = sampling.samples(from: [reading(touch: 1, phase: phase)], at: 0)
            #expect(samples.first?.phase == .lifted)
        }
    }

    @Test func aTouchCanBeReportedLiftedWithoutEverBeingReportedDown() {
        var sampling = Sampling()

        #expect(sampling.samples(from: [reading(touch: 1, phase: .cancelled)], at: 0).first?.phase == .lifted)
    }

    // MARK: - Where a touch is

    /// Converted to millimetres once, here: the stream's normalised positions are not a metric
    /// space.
    @Test func aSamplesPositionIsInMillimetres() {
        var sampling = Sampling()

        let samples = sampling.samples(
            from: [reading(touch: 1, at: Point(x: 0.5, y: 0.5))], at: 0
        )

        // Half of what the reading reported, at 72 dpi, in millimetres.
        let halfWidth: Double = 442 * 25.4 / 72 / 2
        let halfHeight: Double = 312 * 25.4 / 72 / 2
        #expect(abs((samples.first?.position.x ?? 0) - halfWidth) < 1e-9)
        #expect(abs((samples.first?.position.y ?? 0) - halfHeight) < 1e-9)
    }

    @Test func aSampleCarriesTheSizeOfTheTrackpadItWasReportedOn() {
        var sampling = Sampling()

        let reported = reading(touch: 1)
        let samples = sampling.samples(from: [reported], at: 0)

        #expect(samples.first?.size == reported.size)
    }

    // MARK: - How many touches are down

    /// The count the event filter judges a scroll by: lifted touches are left out.
    @Test func theTouchesDownAreCountedFromTheLastReport() {
        var sampling = Sampling()

        _ = sampling.samples(
            from: [reading(touch: 1), reading(touch: 2), reading(touch: 3, phase: .ended)], at: 0
        )

        #expect(sampling.touchesDown == 2)
    }

    /// A second trackpad reporting replaces the first's count rather than adding to it.
    @Test func theTouchesDownAreTheLastReportingTrackpads() {
        var sampling = Sampling()

        _ = sampling.samples(from: [reading(touch: 1, on: 1), reading(touch: 2, on: 1)], at: 0)
        _ = sampling.samples(from: [reading(touch: 3, on: 2)], at: 0.01)

        #expect(sampling.touchesDown == 1)
    }

    /// A lift during the dead window was never reported, so the last report is about nothing.
    @Test func forgettingTheTouchesZeroesTheTouchesDown() {
        var sampling = Sampling()
        _ = sampling.samples(from: [reading(touch: 1), reading(touch: 2)], at: 0)

        sampling.forgetTouches()

        #expect(sampling.touchesDown == 0)
    }

    @Test func forgettingEverythingZeroesTheTouchesDown() {
        var sampling = Sampling()
        _ = sampling.samples(from: [reading(touch: 1), reading(touch: 2)], at: 0)

        sampling.forgetAll()

        #expect(sampling.touchesDown == 0)
    }

    // MARK: - A touch across the lift it never made

    /// A trackpad ends and re-begins a touch while the finger stays; `NSTouch` carries one identity
    /// across both.
    @Test func aTouchThatLandsAgainAfterLiftingIsTheSameTouch() {
        var sampling = Sampling()

        let landed = sampling.samples(from: [reading(touch: 1, phase: .began)], at: 0)
        _ = sampling.samples(from: [reading(touch: 1, phase: .ended)], at: 1)
        let again = sampling.samples(from: [reading(touch: 1, phase: .began)], at: 2)

        #expect(again.first?.touch == landed.first?.touch)
    }

    /// Forgetting must sit above the gaps within one touch and below the stream's reuse of an
    /// identity.
    @Test func aTouchUnmentionedForLongEnoughIsNumberedAfresh() {
        var sampling = Sampling()

        let landed = sampling.samples(from: [reading(touch: 1, phase: .began)], at: 0)
        _ = sampling.samples(from: [reading(touch: 1, phase: .ended)], at: 1)
        let again = sampling.samples(from: [reading(touch: 1, phase: .began)], at: 5)

        #expect(again.first?.touch != landed.first?.touch)
    }

    // MARK: - What forgetting everything forgets

    /// A forgotten trackpad must not return under its old number: it may now stand for other
    /// hardware.
    @Test func aTrackpadSeenAgainAfterForgettingEverythingIsNumberedAfresh() {
        var sampling = Sampling()
        let before = sampling.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sampling.forgetAll()
        let after = sampling.samples(from: [reading(touch: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad != after.first?.trackpad)
    }

    /// A lift on a departing trackpad is never reported, so the number must leave with the
    /// trackpads.
    @Test func forgettingEverythingForgetsTheTouchesToo() {
        var sampling = Sampling()
        let landed = sampling.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sampling.forgetAll()
        let again = sampling.samples(from: [reading(touch: 1, on: 5)], at: 1)

        #expect(landed.first?.touch != again.first?.touch)
    }

    // MARK: - What forgetting the touches forgets

    /// A lift during the gap was never reported, so its number would stand for a gone finger.
    @Test func forgettingTheTouchesForgetsEveryTouch() {
        var sampling = Sampling()
        let landed = sampling.samples(from: [reading(touch: 1)], at: 0)

        sampling.forgetTouches()
        let again = sampling.samples(from: [reading(touch: 1)], at: 1)

        #expect(landed.first?.touch != again.first?.touch)
    }

    @Test func forgettingTheTouchesLeavesTrackpadNumbersAlone() {
        var sampling = Sampling()
        let before = sampling.samples(from: [reading(touch: 1, on: 5)], at: 0)

        sampling.forgetTouches()
        let after = sampling.samples(from: [reading(touch: 2, on: 5)], at: 1)

        #expect(before.first?.trackpad == after.first?.trackpad)
    }
}
