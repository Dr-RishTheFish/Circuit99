import CoreGraphics
import Foundation
import Observation
import Circuit99Engine

@MainActor
@Observable
final class NavigationCoordinator {
    private(set) var route: AppRoute = .elevator
    var activeModal: ActiveModal?
    private(set) var doorPhase: ElevatorDoorPhase = .closed
    private(set) var doorProgress: CGFloat = 0
    private(set) var isTransitioning: Bool = false

    private(set) var directoryNotice: String?
    private(set) var elevatorNotice: String?
    private(set) var completionNotice: String?
    private(set) var lastCompletionContext: CompletionContext?
    private(set) var activeChallengeReplayNonce: Int = 0
    private(set) var isReplayLaunch: Bool = false

    private let doorAnimationDuration: Duration
    private let reduceMotionDuration: Duration
    private let completionGuardDuration: Duration
    private var transitionTask: Task<Void, Never>?

    init(
        doorAnimationDuration: Duration = .milliseconds(380),
        reduceMotionDuration: Duration = .milliseconds(150),
        completionGuardDuration: Duration = .milliseconds(200)
    ) {
        self.doorAnimationDuration = doorAnimationDuration
        self.reduceMotionDuration = reduceMotionDuration
        self.completionGuardDuration = completionGuardDuration
    }

    func openDirectory() {
        guard !isTransitioning else { return }
        directoryNotice = nil
        activeModal = .directory
    }

    func openSettings() {
        guard !isTransitioning else { return }
        activeModal = .settings
    }

    func dismissModal() {
        activeModal = nil
        directoryNotice = nil
    }

    func clearNotices() {
        directoryNotice = nil
        elevatorNotice = nil
        completionNotice = nil
    }

    @discardableResult
    func launchFloor(
        _ floorID: Int,
        descriptors: [FloorDescriptor],
        progression: ProgressionState,
        reduceMotion: Bool
    ) -> Bool {
        launchFloorInternal(
            floorID,
            descriptors: descriptors,
            progression: progression,
            reduceMotion: reduceMotion,
            triggeredFromElevator: false
        )
    }

    @discardableResult
    func ascendFromElevator(
        descriptors: [FloorDescriptor],
        progression: ProgressionState,
        reduceMotion: Bool
    ) -> Bool {
        guard !isTransitioning else { return false }
        let targetFloorID = progression.currentTargetFloorID
        return launchFloorInternal(
            targetFloorID,
            descriptors: descriptors,
            progression: progression,
            reduceMotion: reduceMotion,
            triggeredFromElevator: true
        )
    }

    func completeChallenge(_ context: CompletionContext) {
        guard !isTransitioning else { return }
        transitionTask?.cancel()
        transitionTask = nil

        lastCompletionContext = context
        activeModal = nil
        clearNotices()
        doorPhase = .open
        doorProgress = 1

        if context.floorID >= ProgressionState.prototypePlayableCap {
            route = .workshopComplete
        } else {
            route = .completion(context)
        }

        if completionGuardDuration > .zero {
            isTransitioning = true
            let duration = completionGuardDuration
            transitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: duration)
                guard let self, !Task.isCancelled else { return }
                self.isTransitioning = false
                self.transitionTask = nil
            }
        }
    }

    func completeChallenge(
        floorID: Int,
        topicTitle: String,
        stars: Int,
        isAssisted: Bool,
        workedSolution: WorkedSolution
    ) {
        completeChallenge(
            CompletionContext(
                floorID: floorID,
                topicTitle: topicTitle,
                stars: stars,
                isAssisted: isAssisted,
                workedSolution: workedSolution
            )
        )
    }

    @discardableResult
    func nextFloor(
        from currentFloorID: Int,
        descriptors: [FloorDescriptor],
        progression: ProgressionState,
        reduceMotion: Bool
    ) -> Bool {
        guard !isTransitioning else { return false }

        if currentFloorID >= ProgressionState.prototypePlayableCap {
            completionNotice = nil
            route = .workshopComplete
            return true
        }

        let targetFloorID = currentFloorID + 1
        guard let descriptor = descriptors.first(where: { $0.floorID == targetFloorID }) else {
            completionNotice = "Floor \(Self.formattedFloor(targetFloorID)) is not registered in this tower."
            return false
        }

        guard descriptor.isImplementedInPrototype, descriptor.engineDomain != .futureReserved else {
            completionNotice = "Floor \(Self.formattedFloor(targetFloorID)) lies beyond the restored section (Floors 01–10)."
            return false
        }

        if case .locked = progression.status(for: targetFloorID) {
            completionNotice = "Floor \(Self.formattedFloor(targetFloorID)) is locked. Complete Floor \(Self.formattedFloor(currentFloorID)) to unlock it."
            return false
        }

        guard descriptor.isAvailableInCurrentBuild else {
            completionNotice = "Floor \(Self.formattedFloor(targetFloorID)) is unlocked in your progression, and awaits upcoming floor integration."
            return false
        }

        completionNotice = nil
        directoryNotice = nil
        elevatorNotice = nil
        isReplayLaunch = false
        activeChallengeReplayNonce += 1
        doorPhase = .open
        doorProgress = 1

        if reduceMotion {
            route = .challenge(floorID: targetFloorID)
        } else {
            isTransitioning = true
            let duration = Duration.milliseconds(120)
            transitionTask?.cancel()
            transitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: duration)
                guard let self, !Task.isCancelled else { return }
                self.route = .challenge(floorID: targetFloorID)
                self.isTransitioning = false
                self.transitionTask = nil
            }
        }
        return true
    }

    func replayFloor(_ floorID: Int) {
        guard !isTransitioning else { return }
        transitionTask?.cancel()
        transitionTask = nil

        clearNotices()
        activeModal = nil
        doorPhase = .open
        doorProgress = 1
        isReplayLaunch = true
        activeChallengeReplayNonce += 1
        route = .challenge(floorID: floorID)
    }

    func returnToElevator(reduceMotion: Bool = false) {
        guard !isTransitioning else { return }
        transitionTask?.cancel()
        transitionTask = nil

        activeModal = nil
        clearNotices()

        if doorProgress <= 0 && route == .elevator {
            doorPhase = .closed
            doorProgress = 0
            return
        }

        isTransitioning = true
        doorPhase = .closing
        doorProgress = 1
        route = .elevator

        let duration = reduceMotion ? reduceMotionDuration : doorAnimationDuration
        transitionTask = Task { @MainActor [weak self] in
            // Allow SwiftUI one render tick with doors open before animating shut.
            try? await Task.sleep(for: .milliseconds(16))
            guard let self, !Task.isCancelled else { return }
            self.doorProgress = 0
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self.doorPhase = .closed
            self.isTransitioning = false
            self.transitionTask = nil
        }
    }

    func waitForPendingTransition() async {
        await transitionTask?.value
    }

    private func launchFloorInternal(
        _ floorID: Int,
        descriptors: [FloorDescriptor],
        progression: ProgressionState,
        reduceMotion: Bool,
        triggeredFromElevator: Bool
    ) -> Bool {
        guard !isTransitioning else { return false }

        guard let descriptor = descriptors.first(where: { $0.floorID == floorID }) else {
            publishLaunchBlockedNotice(
                "Floor \(Self.formattedFloor(floorID)) is not available in this tower.",
                triggeredFromElevator: triggeredFromElevator
            )
            return false
        }

        if floorID > ProgressionState.prototypePlayableCap
            || !descriptor.isImplementedInPrototype
            || descriptor.engineDomain == .futureReserved {
            publishLaunchBlockedNotice(
                "Floor \(Self.formattedFloor(floorID)) lies beyond the restored section (Floors 01–10).",
                triggeredFromElevator: triggeredFromElevator
            )
            return false
        }

        if case .locked = progression.status(for: floorID) {
            let previous = max(1, floorID - 1)
            publishLaunchBlockedNotice(
                "Floor \(Self.formattedFloor(floorID)) is locked. Complete Floor \(Self.formattedFloor(previous)) to unlock it.",
                triggeredFromElevator: triggeredFromElevator
            )
            return false
        }

        guard descriptor.isAvailableInCurrentBuild else {
            publishLaunchBlockedNotice(
                "Floor \(Self.formattedFloor(floorID)) is unlocked in your progression, and is not yet open in this vertical-slice build.",
                triggeredFromElevator: triggeredFromElevator
            )
            return false
        }

        clearNotices()
        activeModal = nil
        isReplayLaunch = false
        activeChallengeReplayNonce += 1
        isTransitioning = true
        doorPhase = .opening
        doorProgress = 1

        let duration = reduceMotion ? reduceMotionDuration : doorAnimationDuration
        transitionTask?.cancel()
        transitionTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: duration)
            guard let self, !Task.isCancelled else { return }
            self.doorPhase = .open
            self.route = .challenge(floorID: floorID)
            self.isTransitioning = false
            self.transitionTask = nil
        }
        return true
    }

    private func publishLaunchBlockedNotice(_ message: String, triggeredFromElevator: Bool) {
        directoryNotice = message
        if triggeredFromElevator {
            elevatorNotice = message
        }
    }

    private static func formattedFloor(_ floorID: Int) -> String {
        String(format: "%02d", floorID)
    }
}
