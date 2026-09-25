import Foundation
import Observation
import enum Recognition.Gesture

/// The sheet that sets the app up. Decided at launch and only then, and owed until the finish step
/// records it, so quitting halfway shows it again. The views lay this out and decide nothing. Steps
/// are fixed when it opens: one appearing mid-way would change what progress says is left.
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
    private let systemGestures: SystemGestures
    private let defaults: UserDefaults
    private let bringToFront: @MainActor () -> Void

    /// The onboarding this launch owes, or nil. `bringToFront` is handed in so a test can drive
    /// every step without taking the foreground.
    init?(
        permission: AccessibilityPermission,
        isOn: Bool,
        boundActions: BoundActions,
        systemGestures: SystemGestures,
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
        let asksPermission = !permission.isTrusted && (isOwed || isOn)
        steps = (asksPermission ? [.permission] : [])
            + (isOwed && offersMiddleClick ? [.middleClick] : [])
            + (isOwed ? [.finish] : [])
        guard let first = steps.first else { return nil }
        step = first
        self.isOwed = isOwed
        self.permission = permission
        self.boundActions = boundActions
        self.systemGestures = systemGestures
        self.defaults = defaults
        self.bringToFront = bringToFront

        // Only on the permission step: somebody who chose Set Up Later is not pulled back.
        onEveryChange(self) { onboarding in
            guard onboarding.step == .permission, onboarding.permission.isTrusted else { return }
            onboarding.bringToFront()
            onboarding.advance()
        }
    }

    private static func isOwed(on defaults: UserDefaults) -> Bool {
        !defaults.bool(forKey: finishedKey)
    }

    private static let finishedKey = "hasFinishedOnboarding"

    // MARK: - What the steps say

    /// Three, or four while Look up owns the three-finger tap.
    var middleClickFingers: Int {
        let offer = systemGestures.owner(of: Self.offeredTaps[0]) == nil
            ? Self.offeredTaps[0] : Self.offeredTaps[1]
        return offer.fingers
    }

    private static let offeredTaps: [Gesture] = [
        .taps(fingers: 3, count: 1), .taps(fingers: 4, count: 1),
    ]

    /// What the finish step says, read live: the permission first, then what was chosen.
    var ending: Ending {
        guard permission.isTrusted else { return .permissionMissing }
        let running = OfferedGestures.all.filter { boundActions.status(of: $0)?.isRunning == true }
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
        boundActions[.taps(fingers: middleClickFingers, count: 1)] = .middleClick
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
