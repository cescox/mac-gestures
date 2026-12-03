import Foundation
import Observation
import struct Recognition.Gesture

/// The window that sets the app up. Decided at launch and only then, and owed until the finish step
/// records it, so quitting halfway shows it again. The views lay this out and decide nothing.
@MainActor
@Observable
final class Onboarding {
    enum Step {
        case welcome
        case permission
        case middleClick
        case finish
    }

    let steps: [Step]
    private(set) var step: Step?
    private(set) var isWaiting = false
    /// Whether onboarding has never been finished on this Mac.
    let isOwed: Bool

    private let permission: Permission
    private let boundActions: BoundActions
    private let systemOptions: SystemOptions
    private let defaults: UserDefaults
    private let bringToFront: @MainActor () -> Void

    /// The onboarding this launch owes, or nil. `bringToFront` is handed in so a test can drive
    /// every step without taking the foreground.
    init?(
        permission: Permission,
        isOn: Bool,
        boundActions: BoundActions,
        systemOptions: SystemOptions,
        defaults: UserDefaults,
        bringToFront: @escaping @MainActor () -> Void
    ) {
        let isOwed = Self.isOwed(on: defaults)
        // Never over a tap already chosen, at either finger count: Look up can move the offer.
        let offersMiddleClick =
            !OfferedGestures.all.contains { boundActions[$0] == .middleClick }
            && Self.offeredTaps.allSatisfy { boundActions[$0] == nil }
        // Somebody who switched the app off is not pulled into a window about a permission nothing
        // uses.
        let asksPermission = !permission.isAllowed && (isOwed || isOn)
        steps = (isOwed ? [.welcome] : [])
            + (asksPermission ? [.permission] : [])
            + (isOwed && offersMiddleClick ? [.middleClick] : [])
            + (isOwed ? [.finish] : [])
        guard let first = steps.first else { return nil }
        step = first
        self.isOwed = isOwed
        self.permission = permission
        self.boundActions = boundActions
        self.systemOptions = systemOptions
        self.defaults = defaults
        self.bringToFront = bringToFront

        // Only on the permission step: somebody who chose Set Up Later is not pulled back.
        onEveryChange(self) { onboarding in
            guard onboarding.step == .permission, onboarding.permission.isAllowed else { return }
            onboarding.bringToFront()
            onboarding.next()
        }
    }

    private static func isOwed(on defaults: UserDefaults) -> Bool {
        !defaults.bool(forKey: finishedKey)
    }

    private static let finishedKey = "hasFinishedOnboarding"

    // MARK: - What the steps say

    /// Whether Look up has the three-finger tap, which moves the offer to four fingers. Read live.
    private var isLookUpOnThreeFingers: Bool {
        switch systemOptions.owner(of: Self.threeFingerTap) {
        case .lookUp?: true
        case .threeFingerDrag?, .pagesWithThreeFingers?, .spacesWithThreeFingers?,
            .spacesWithFourFingers?, .missionControlWithThreeFingers?, .appExposeWithThreeFingers?,
            .missionControlWithFourFingers?, .appExposeWithFourFingers?, nil:
            false
        }
    }

    /// The tap middle click is on once added; until then the one offered: three, or four while
    /// Look up owns the three-finger tap.
    var middleClickFingers: Int {
        (middleClick ?? offeredTap).fingers
    }

    private var offeredTap: Gesture {
        isLookUpOnThreeFingers ? Self.fourFingerTap : Self.threeFingerTap
    }

    private static let threeFingerTap = Gesture.tap(fingers: 3, count: 1)
    private static let fourFingerTap = Gesture.tap(fingers: 4, count: 1)
    private static let offeredTaps = [threeFingerTap, fourFingerTap]

    /// Whether macOS lets the app see the trackpad, read live.
    var isAllowed: Bool {
        permission.isAllowed
    }

    private var middleClick: Gesture? {
        Self.offeredTaps.first { boundActions[$0] == .middleClick }
    }

    /// Whether a tap now middle-clicks, so the middle-click step has it to try.
    var isMiddleClickAdded: Bool {
        middleClick != nil
    }

    /// Whether Back has a step to return to.
    var hasStepBefore: Bool {
        (step.flatMap(steps.firstIndex) ?? 0) > 0
    }

    // MARK: - The buttons

    /// The step after this one, or the end. A permission granted meanwhile is passed over.
    func next() {
        move(by: 1)
    }

    /// The step before this one; the first step stays.
    func back() {
        move(by: -1)
    }

    func askForPermission() {
        permission.ask()
        isWaiting = true
    }

    /// Binds the offered tap and stays, so it can be tried here.
    func addMiddleClick() {
        boundActions[offeredTap] = .middleClick
    }

    /// Ends onboarding and records it as finished. Answers the finger count whose page opens next.
    func finish() -> Int {
        defaults.set(true, forKey: Self.finishedKey)
        step = nil
        isWaiting = false
        return middleClick?.fingers ?? OfferedGestures.fingerCounts[0]
    }

    private func move(by offset: Int) {
        guard let current = step.flatMap(steps.firstIndex) else { return }
        var index = current + offset
        while steps.indices.contains(index), steps[index] == .permission, permission.isAllowed {
            index += offset
        }
        isWaiting = false
        if index < 0 { return }
        step = steps.indices.contains(index) ? steps[index] : nil
    }
}
