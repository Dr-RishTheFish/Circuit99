import XCTest
@testable import Circuit99
import Circuit99Engine

final class NavigationCoordinatorTests: XCTestCase {
    private func makeUnimplementedFloor02Descriptors() -> [FloorDescriptor] {
        FloorCatalog.descriptors.map { descriptor in
            FloorDescriptor(
                floorID: descriptor.floorID,
                title: descriptor.title,
                topic: descriptor.topic,
                mode: descriptor.mode,
                isImplementedInPrototype: descriptor.isImplementedInPrototype,
                isAvailableInCurrentBuild: descriptor.floorID == 1,
                engineDomain: descriptor.engineDomain
            )
        }
    }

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
        let unimplementedFloor02Descriptors = makeUnimplementedFloor02Descriptors()

        var progressMap = ProgressionState().progressByFloor
        progressMap[1] = FloorProgressDTO(floorID: 1, isUnlocked: true, isCompleted: true, bestStars: 3, attemptCount: 1)
        progressMap[2] = FloorProgressDTO(floorID: 2, isUnlocked: true, isCompleted: false)
        let progression = ProgressionState(progressByFloor: progressMap)

        XCTAssertEqual(progression.status(for: 2), .current)
        XCTAssertEqual(progression.currentTargetFloorID, 2)

        coordinator.openDirectory()
        let directoryLaunch = coordinator.launchFloor(
            2,
            descriptors: unimplementedFloor02Descriptors,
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
            descriptors: unimplementedFloor02Descriptors,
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

        // Synthetic vertical-slice guard: Floor 02 is unlocked but marked unavailable in build.
        let blockedNext = coordinator.nextFloor(
            from: 1,
            descriptors: makeUnimplementedFloor02Descriptors(),
            progression: progression,
            reduceMotion: false
        )
        XCTAssertFalse(blockedNext)
        XCTAssertEqual(coordinator.route, .completion(context))
        XCTAssertNotNil(coordinator.completionNotice)

        // Live catalog: Floor 02 is available and advances cleanly.
        let allowedNext = coordinator.nextFloor(
            from: 1,
            descriptors: FloorCatalog.descriptors,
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

    @MainActor
    func testProceduralAudioServiceDegradesGracefullyAcrossAllEvents() {
        let audio = ProceduralAudioService(isEnabled: true)
        XCTAssertTrue(audio.isEnabled)

        let events: [FeedbackEvent] = [
            .elevatorAscend,
            .elevatorReturn,
            .sliderStep,
            .slotSelect,
            .partAssign,
            .keypadKey,
            .hintReveal,
            .diagnosticWarning,
            .challengeCleared,
            .workshopCompleted
        ]
        for event in events {
            audio.play(event: event)
        }

        audio.setEnabled(false)
        XCTAssertFalse(audio.isEnabled)
        audio.play(event: .challengeCleared)
    }
}
