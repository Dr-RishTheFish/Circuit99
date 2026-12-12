import XCTest
@testable import Circuit99
import Circuit99Engine

final class NavigationCoordinatorTests: XCTestCase {
    @MainActor
    func testAscendFromElevatorDebouncesDuplicateTapsAndOpensDoors() async {
        let coordinator = NavigationCoordinator(
            doorAnimationDuration: .milliseconds(50),
            reduceMotionDuration: .milliseconds(20)
        )
        let progression = ProgressionState()

        let firstStarted = coordinator.ascendFromElevator(
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        let secondStarted = coordinator.ascendFromElevator(
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )

        XCTAssertTrue(firstStarted)
        XCTAssertFalse(secondStarted)
        XCTAssertTrue(coordinator.isTransitioning)
        XCTAssertEqual(coordinator.doorPhase, .opening)
        XCTAssertEqual(coordinator.doorProgress, 1)

        await coordinator.waitForPendingTransition()

        XCTAssertFalse(coordinator.isTransitioning)
        XCTAssertEqual(coordinator.doorPhase, .open)
        XCTAssertEqual(coordinator.route, .challenge(floorID: 1))
    }

    @MainActor
    func testLaunchFloorFromDirectoryDebouncesAndDismissesModal() async {
        let coordinator = NavigationCoordinator(
            doorAnimationDuration: .milliseconds(40),
            reduceMotionDuration: .milliseconds(15)
        )
        let progression = ProgressionState()

        coordinator.openDirectory()
        XCTAssertEqual(coordinator.activeModal, .directory)

        let firstLaunch = coordinator.launchFloor(
            1,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: true
        )
        let secondLaunch = coordinator.launchFloor(
            1,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: true
        )

        XCTAssertTrue(firstLaunch)
        XCTAssertFalse(secondLaunch)
        XCTAssertNil(coordinator.activeModal)
        XCTAssertTrue(coordinator.isTransitioning)

        await coordinator.waitForPendingTransition()

        XCTAssertEqual(coordinator.route, .challenge(floorID: 1))
        XCTAssertFalse(coordinator.isTransitioning)
    }

    @MainActor
    func testFloor02UnlockedVerticalSliceGuardBlocksNavigationWithRestrainedNotice() {
        let coordinator = NavigationCoordinator(
            doorAnimationDuration: .milliseconds(40),
            reduceMotionDuration: .milliseconds(15)
        )
        var progressMap = ProgressionState().progressByFloor
        progressMap[1] = FloorProgressDTO(floorID: 1, isUnlocked: true, isCompleted: true, bestStars: 3, attemptCount: 1)
        progressMap[2] = FloorProgressDTO(floorID: 2, isUnlocked: true, isCompleted: false)
        let progression = ProgressionState(progressByFloor: progressMap)

        XCTAssertEqual(progression.status(for: 2), .current)
        XCTAssertEqual(progression.currentTargetFloorID, 2)

        coordinator.openDirectory()
        let directoryLaunch = coordinator.launchFloor(
            2,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(directoryLaunch)
        XCTAssertFalse(coordinator.isTransitioning)
        XCTAssertEqual(coordinator.route, .elevator)
        XCTAssertEqual(coordinator.activeModal, .directory)
        XCTAssertNotNil(coordinator.directoryNotice)

        coordinator.dismissModal()
        let elevatorAscend = coordinator.ascendFromElevator(
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(elevatorAscend)
        XCTAssertFalse(coordinator.isTransitioning)
        XCTAssertEqual(coordinator.route, .elevator)
        XCTAssertNotNil(coordinator.elevatorNotice)
    }

    @MainActor
    func testLockedAndFutureFloorsBlockedWithRestrainedDirectoryNotice() {
        let coordinator = NavigationCoordinator()
        let progression = ProgressionState()

        let lockedLaunch = coordinator.launchFloor(
            3,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(lockedLaunch)
        XCTAssertEqual(coordinator.route, .elevator)
        XCTAssertTrue(coordinator.directoryNotice?.contains("03") == true)

        let futureLaunch = coordinator.launchFloor(
            42,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(futureLaunch)
        XCTAssertEqual(coordinator.route, .elevator)
        XCTAssertTrue(coordinator.directoryNotice?.contains("01–10") == true)
    }

    @MainActor
    func testCompletionNextFloorReplayWorkshopCompleteAndReturnToElevator() async {
        let coordinator = NavigationCoordinator(
            doorAnimationDuration: .milliseconds(30),
            reduceMotionDuration: .milliseconds(15),
            completionGuardDuration: .zero
        )
        let solution = WorkedSolution(
            formula: "V = IR",
            substitution: "R = 12 V / 3 A = 4 Ω",
            resultWithUnits: "4 Ω",
            meaning: "4 Ω limits current to 3.00 A."
        )
        let context = CompletionContext(
            floorID: 1,
            topicTitle: "Ohm's Law",
            stars: 3,
            isAssisted: false,
            workedSolution: solution
        )

        coordinator.completeChallenge(context)
        XCTAssertEqual(coordinator.route, .completion(context))

        var progressMap = ProgressionState().progressByFloor
        progressMap[1] = FloorProgressDTO(floorID: 1, isUnlocked: true, isCompleted: true, bestStars: 3, attemptCount: 1)
        progressMap[2] = FloorProgressDTO(floorID: 2, isUnlocked: true, isCompleted: false)
        let progression = ProgressionState(progressByFloor: progressMap)

        // Vertical slice: Floor 02 is unlocked but not yet open in this build.
        let blockedNext = coordinator.nextFloor(
            from: 1,
            descriptors: FloorCatalog.descriptors,
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(blockedNext)
        XCTAssertEqual(coordinator.route, .completion(context))
        XCTAssertNotNil(coordinator.completionNotice)

        // When Floor 02 becomes available in build, nextFloor transitions directly to Floor 02.
        let allAvailableDescriptors = FloorCatalog.descriptors.map { descriptor in
            FloorDescriptor(
                floorID: descriptor.floorID,
                title: descriptor.title,
                topic: descriptor.topic,
                mode: descriptor.mode,
                isImplementedInPrototype: descriptor.isImplementedInPrototype,
                isAvailableInCurrentBuild: descriptor.floorID <= 10,
                engineDomain: descriptor.engineDomain
            )
        }
        let allowedNext = coordinator.nextFloor(
            from: 1,
            descriptors: allAvailableDescriptors,
            progression: progression,
            reduceMotion: true
        )
        XCTAssertTrue(allowedNext)
        XCTAssertEqual(coordinator.route, .challenge(floorID: 2))

        // Replay floor increments nonce and marks replay launch.
        let nonceBeforeReplay = coordinator.activeChallengeReplayNonce
        coordinator.replayFloor(1)
        XCTAssertEqual(coordinator.route, .challenge(floorID: 1))
        XCTAssertTrue(coordinator.isReplayLaunch)
        XCTAssertEqual(coordinator.activeChallengeReplayNonce, nonceBeforeReplay + 1)

        // Completing Floor 10 transitions directly to Workshop Complete.
        coordinator.completeChallenge(
            floorID: 10,
            topicTitle: "Restore the Workshop",
            stars: 3,
            isAssisted: false,
            workedSolution: solution
        )
        XCTAssertEqual(coordinator.route, .workshopComplete)
        XCTAssertEqual(coordinator.lastCompletionContext?.floorID, 10)

        // Returning to Elevator closes doors cleanly.
        coordinator.returnToElevator(reduceMotion: true)
        XCTAssertEqual(coordinator.route, .elevator)
        XCTAssertTrue(coordinator.isTransitioning)

        await coordinator.waitForPendingTransition()

        XCTAssertFalse(coordinator.isTransitioning)
        XCTAssertEqual(coordinator.doorPhase, .closed)
        XCTAssertEqual(coordinator.doorProgress, 0)
    }

    @MainActor
    func testCompleteChallengeDebouncesImmediatePostSubmitActions() async {
        let coordinator = NavigationCoordinator(
            doorAnimationDuration: .milliseconds(40),
            reduceMotionDuration: .milliseconds(15),
            completionGuardDuration: .milliseconds(60)
        )
        let solution = WorkedSolution(
            formula: "V = IR",
            substitution: "R = 12 V / 3 A = 4 Ω",
            resultWithUnits: "4 Ω",
            meaning: "4 Ω limits current to 3.00 A."
        )
        let context = CompletionContext(
            floorID: 1,
            topicTitle: "Ohm's Law",
            stars: 3,
            isAssisted: false,
            workedSolution: solution
        )

        coordinator.completeChallenge(context)
        XCTAssertEqual(coordinator.route, .completion(context))
        XCTAssertTrue(coordinator.isTransitioning)

        // Rapid double-tap spillover must not trigger replay or returnToElevator while transitioning.
        coordinator.replayFloor(1)
        coordinator.returnToElevator(reduceMotion: true)
        XCTAssertEqual(coordinator.route, .completion(context))

        await coordinator.waitForPendingTransition()
        XCTAssertFalse(coordinator.isTransitioning)

        coordinator.replayFloor(1)
        XCTAssertEqual(coordinator.route, .challenge(floorID: 1))
    }
}
