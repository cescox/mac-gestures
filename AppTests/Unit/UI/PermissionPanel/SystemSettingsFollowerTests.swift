import Foundation
import Testing

/// When the panel moves beside System Settings, and when it stops waiting for it.
@Suite struct SystemSettingsFollowerTests {
    private let start = ContinuousClock.now
    private let frame = NSRect(x: 611, y: 133, width: 740, height: 812)
    private let moved = NSRect(x: 650, y: 133, width: 740, height: 812)

    @Test func aFrameSeenOnceIsStillMoving() {
        var follower = SystemSettingsFollower(startedAt: start)

        #expect(follower.rest(frame) == nil)
    }

    @Test func aFrameSeenTwiceInARowIsTheFirstToStandBeside() {
        var follower = SystemSettingsFollower(startedAt: start)
        _ = follower.rest(frame)

        let rest = follower.rest(frame)

        #expect(rest?.frame == frame)
        #expect(rest?.isFirst == true)
    }

    @Test func aFrameAlreadyStoodBesideIsNotOfferedAgain() {
        var follower = standing(beside: frame)

        #expect(follower.rest(frame) == nil)
    }

    /// One move for a drag, at its end, rather than one per look.
    @Test func aWindowDraggedComesToRestOnceItStops() {
        var follower = standing(beside: frame)

        #expect(follower.rest(moved) == nil)
        let rest = follower.rest(moved)
        #expect(rest?.frame == moved)
        #expect(rest?.isFirst == false)
    }

    @Test func theWindowIsWaitedForWhileSystemSettingsStarts() {
        let follower = SystemSettingsFollower(startedAt: start)

        #expect(follower.waits(isRunning: true, at: start + .seconds(1)))
    }

    @Test func aWindowThatNeverComesIsWaitedForOnlySoLong() {
        let follower = SystemSettingsFollower(startedAt: start)

        #expect(!follower.waits(isRunning: true, at: start + SystemSettingsFollower.patience))
    }

    /// Behind another app, minimised or on another Space: it comes back.
    @Test func aWindowOnceStoodBesideIsWaitedForAsLongAsItTakes() {
        let follower = standing(beside: frame)

        #expect(follower.hasStoodBeside)
        #expect(follower.waits(isRunning: true, at: start + .seconds(600)))
    }

    @Test func systemSettingsQuitIsNotWaitedFor() {
        let follower = standing(beside: frame)

        #expect(!follower.waits(isRunning: false, at: start + .seconds(1)))
    }

    private func standing(beside frame: NSRect) -> SystemSettingsFollower {
        var follower = SystemSettingsFollower(startedAt: start)
        _ = follower.rest(frame)
        _ = follower.rest(frame)
        return follower
    }
}
