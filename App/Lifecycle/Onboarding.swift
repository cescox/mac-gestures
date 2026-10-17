import Foundation
import Observation
import struct Recognition.Gesture

/// The sheet that sets the app up. Decided at launch and only then, and owed until the finish step
/// records it, so quitting halfway shows it again. The views lay this out and decide nothing.
@MainActor
@Observable
final class Onboarding {
    enum Step {
        case permission
        case middleClick
        case finish
    }

    enum Ending: Equatable {
        case readyWithMiddleClick(fingers: Int)
        /// Nothing runs: nothing is bound, or macOS or the Multiple taps switch has it all.
        case readyWithNothingRunning
        case readyWithGesturesChosen
        case middleClickWithheld
        case permissionMissing
    }

    let steps: [Step]
    private(set) var step: Step?
    private(set) var isWaiting = false
    /// Whether onboarding has never been finished on this Mac.
    let isOwed: Bool

    private let permission: AccessibilityPermission
    private let boundActions: BoundActions
    private let systemOptions: SystemOptions
    private let defaults: UserDefaults
    private let bringToFront: @MainActor () -> Void

    /// The onboarding this launch owes, or nil. `bringToFront` is handed in so a test can drive
    /// every step without taking the foreground.
    init?(
        permission: AccessibilityPermission,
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
        steps = (asksPermission ? [.permission] : [])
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
            onboarding.advance()
        }
    }

    private static func isOwed(on defaults: UserDefaults) -> Bool {
        !defaults.bool(forKey: finishedKey)
    }

    private static let finishedKey = "hasFinishedOnboarding"

    // MARK: - What the steps say

    /// Whether Look up has the three-finger tap, which moves the offer to four fingers. Read live.
    var isLookUpOnThreeFingers: Bool {
        switch systemOptions.owner(of: Self.threeFingerTap) {
        case .lookUp?: true
        case .threeFingerDrag?, .pagesWithThreeFingers?, .spacesWithThreeFingers?,
            .spacesWithFourFingers?, .missionControlWithThreeFingers?, .appExposeWithThreeFingers?,
            .missionControlWithFourFingers?, .appExposeWithFourFingers?, nil:
            false
        }
    }

    /// Three, or four while Look up owns the three-finger tap.
    var middleClickFingers: Int {
        offeredTap.fingers
    }

    private var offeredTap: Gesture {
        isLookUpOnThreeFingers ? Self.fourFingerTap : Self.threeFingerTap
    }

    private static let threeFingerTap = Gesture.tap(fingers: 3, count: 1)
    private static let fourFingerTap = Gesture.tap(fingers: 4, count: 1)
    private static let offeredTaps = [threeFingerTap, fourFingerTap]

    /// What the finish step says, read live: the permission first, then what runs.
    var ending: Ending {
        guard permission.isAllowed else { return .permissionMissing }
        let running = boundActions.running
        if let middleClick {
            if running == [middleClick] { return .readyWithMiddleClick(fingers: middleClick.fingers) }
            if running.isEmpty, boundActions.status(of: middleClick)?.isWithheld == true {
                return .middleClickWithheld
            }
        }
        return running.isEmpty ? .readyWithNothingRunning : .readyWithGesturesChosen
    }

    private var middleClick: Gesture? {
        Self.offeredTaps.first { boundActions[$0] == .middleClick }
    }

    // MARK: - The buttons

    func askForPermission() {
        permission.request()
        isWaiting = true
    }

    func setUpLater() {
        advance()
    }

    func addMiddleClick() {
        boundActions[offeredTap] = .middleClick
        advance()
    }

    func skip() {
        advance()
    }

    /// Ends onboarding and records it as finished. Answers the finger count whose page opens next.
    func finish() -> Int {
        defaults.set(true, forKey: Self.finishedKey)
        advance()
        return middleClick?.fingers ?? OfferedGestures.fingerCounts[0]
    }

    private func advance() {
        let next = step.flatMap(steps.firstIndex).map { $0 + 1 }
        step = next.flatMap { $0 < steps.count ? steps[$0] : nil }
        isWaiting = false
    }
}
