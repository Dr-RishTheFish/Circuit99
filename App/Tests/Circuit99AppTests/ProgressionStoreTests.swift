import XCTest
@testable import Circuit99
import Circuit99Engine

final class ProgressionStoreTests: XCTestCase {
    @MainActor
    func testInitialSeedSequentialUnlocksAndFloor10WorkshopCompletion() {
        let controller = PersistenceController.makeInMemory()
        let store = ProgressionStore(modelContext: controller.mainContext)

        XCTAssertEqual(store.progression.progressByFloor.count, ProgressionState.totalTowerFloors)
        XCTAssertEqual(store.progression.status(for: 1), .current)
        XCTAssertEqual(store.progression.status(for: 2), .locked)
        XCTAssertEqual(store.progression.status(for: 11), .futureUnavailable)
        XCTAssertEqual(store.progression.floorsDiscoveredCount, 0)
        XCTAssertFalse(store.progression.isWorkshopCompleted)

        for floorID in 1...10 {
            XCTAssertTrue(
                store.recordCompletion(
                    floorID: floorID,
                    seed: UInt64(floorID),
                    generatorVersion: 1,
                    submittedAttempts: 1,
                    highestHintTier: 0,
                    isAssisted: false,
                    activeElapsedSeconds: 12,
                    earnedStars: floorID % 2 == 0 ? 2 : 3
                )
            )
            if floorID < 10 {
                XCTAssertEqual(store.progression.progressByFloor[floorID + 1]?.isUnlocked, true)
                XCTAssertEqual(store.progression.currentTargetFloorID, floorID + 1)
            }
        }

        XCTAssertEqual(store.progression.floorsDiscoveredCount, 10)
        XCTAssertTrue(store.progression.isWorkshopCompleted)
        XCTAssertEqual(store.progression.status(for: 11), .futureUnavailable)
        XCTAssertEqual(store.progression.progressByFloor[11]?.isUnlocked, false)
    }

    @MainActor
    func testBestStarsUpgradesAndNeverDowngrades() {
        let controller = PersistenceController.makeInMemory()
        let store = ProgressionStore(modelContext: controller.mainContext)

        XCTAssertTrue(
            store.recordCompletion(
                floorID: 1,
                seed: 1,
                generatorVersion: 1,
                submittedAttempts: 4,
                highestHintTier: 3,
                isAssisted: true,
                activeElapsedSeconds: 40,
                earnedStars: 1
            )
        )
        XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 1)

        XCTAssertTrue(
            store.recordCompletion(
                floorID: 1,
                seed: 2,
                generatorVersion: 1,
                submittedAttempts: 1,
                highestHintTier: 0,
                isAssisted: false,
                activeElapsedSeconds: 18,
                earnedStars: 3
            )
        )
        XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 3)

        XCTAssertTrue(
            store.recordCompletion(
                floorID: 1,
                seed: 3,
                generatorVersion: 1,
                submittedAttempts: 2,
                highestHintTier: 1,
                isAssisted: false,
                activeElapsedSeconds: 25,
                earnedStars: 2
            )
        )
        XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 3)
        XCTAssertEqual(store.progression.progressByFloor[1]?.attemptCount, 3)
    }

    @MainActor
    func testSnapshotUpsertAndTargetedFloorClear() {
        let controller = PersistenceController.makeInMemory()
        let store = ProgressionStore(modelContext: controller.mainContext)

        let firstFloorSnapshot = ActiveSessionSnapshotDTO(
            floorID: 1,
            seed: 10,
            generatorVersion: 1,
            isCanonical: true,
            currentStageIndex: 0,
            workingState: ChallengeWorkingState(numericalInput: "4"),
            submittedAttempts: 1,
            totalIncorrectSubmissions: 1,
            highestHintTier: 0,
            isAssisted: false,
            activeElapsedSeconds: 10,
            completedStageIndices: [],
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        XCTAssertTrue(store.saveActiveSnapshot(firstFloorSnapshot))

        let updatedFirstSnapshot = ActiveSessionSnapshotDTO(
            floorID: 1,
            seed: 10,
            generatorVersion: 1,
            isCanonical: true,
            currentStageIndex: 0,
            workingState: ChallengeWorkingState(numericalInput: "5"),
            submittedAttempts: 2,
            totalIncorrectSubmissions: 2,
            highestHintTier: 1,
            isAssisted: false,
            activeElapsedSeconds: 20,
            completedStageIndices: [],
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        XCTAssertTrue(store.saveActiveSnapshot(updatedFirstSnapshot))
        XCTAssertEqual(store.activeSnapshot(forFloor: 1), updatedFirstSnapshot)

        let secondFloorSnapshot = ActiveSessionSnapshotDTO(
            floorID: 2,
            seed: 20,
            generatorVersion: 1,
            isCanonical: true,
            currentStageIndex: 0,
            workingState: ChallengeWorkingState(numericalInput: "12"),
            submittedAttempts: 0,
            totalIncorrectSubmissions: 0,
            highestHintTier: 0,
            isAssisted: false,
            activeElapsedSeconds: 4,
            completedStageIndices: [],
            updatedAt: Date(timeIntervalSince1970: 300)
        )
        XCTAssertTrue(store.saveActiveSnapshot(secondFloorSnapshot))
        XCTAssertEqual(store.activeSnapshot, secondFloorSnapshot)

        XCTAssertTrue(store.clearActiveSnapshot(forFloor: 2))
        XCTAssertNil(store.activeSnapshot(forFloor: 2))
        XCTAssertEqual(store.activeSnapshot, updatedFirstSnapshot)
    }

    @MainActor
    func testRecordCompletionConvenienceOverloadWithChallengeSessionState() {
        let controller = PersistenceController.makeInMemory()
        let store = ProgressionStore(modelContext: controller.mainContext)

        let r1 = ComponentID(rawValue: "R1")
        let graph = CircuitGraph(
            id: "floor-1",
            nodes: [CircuitNode(id: .ground)],
            components: [
                CircuitComponent(
                    id: r1,
                    label: "R1",
                    positiveTerminal: .ground,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: 12)
                )
            ],
            presentation: CircuitPresentation(nodePositions: [:], wireSegments: [], componentLayouts: [:])
        )
        let stage = ChallengeStage(
            stageIndex: 0,
            title: "Ohm's Law",
            objectiveText: "Set R1 for 3.00 A.",
            primaryButtonTitle: "RESTORE POWER",
            editableComponentIDs: [r1],
            validationPolicy: .physicalCondition(PhysicalValidationSpec(conditions: [])),
            hints: []
        )
        let instance = ChallengeInstance(
            floorID: 1,
            generatorVersion: 1,
            seed: 42,
            isCanonical: true,
            difficultyClassification: "canonical",
            title: "OHM'S LAW",
            topicTitle: "Ohm's Law",
            mode: .tuning,
            baseGraph: graph,
            stages: [stage],
            workedSolution: WorkedSolution(
                formula: "V = IR",
                substitution: "R = 12 V / 3 A = 4 Ω",
                resultWithUnits: "4 Ω",
                meaning: "4 Ω limits current to 3.00 A."
            )
        )
        var session = ChallengeSessionState(instance: instance)
        session.submittedAttempts = 1
        session.activeElapsedSeconds = 19.5

        XCTAssertTrue(store.recordCompletion(session: session, earnedStars: 3))
        XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 3)
        XCTAssertEqual(store.progression.progressByFloor[2]?.isUnlocked, true)
    }

    @MainActor
    func testHapticMotionAndFeedbackServicesHonorSettingsSafely() {
        final class SpyAudioHandler: FeedbackAudioHandling {
            var playedEvents: [FeedbackEvent] = []
            func play(event: FeedbackEvent) {
                playedEvents.append(event)
            }
        }

        let audioSpy = SpyAudioHandler()
        let feedback = FeedbackService(
            settings: PlayerSettingsDTO(
                soundEnabled: true,
                hapticsEnabled: true,
                showTimer: true,
                reduceMotionOverride: false
            ),
            audioHandler: audioSpy
        )

        feedback.haptics.prepare(for: .sliderDetent)
        feedback.trigger(.sliderStep)
        feedback.trigger(.diagnosticWarning)
        feedback.trigger(.challengeCleared)
        XCTAssertEqual(audioSpy.playedEvents, [.sliderStep, .diagnosticWarning, .challengeCleared])

        XCTAssertFalse(feedback.shouldReduceMotion(environmentReduceMotion: false))
        XCTAssertTrue(feedback.shouldReduceMotion(environmentReduceMotion: true))

        feedback.updateSettings(
            PlayerSettingsDTO(
                soundEnabled: false,
                hapticsEnabled: false,
                showTimer: true,
                reduceMotionOverride: true
            )
        )
        XCTAssertFalse(feedback.haptics.isEnabled)
        XCTAssertTrue(feedback.shouldReduceMotion(environmentReduceMotion: false))
        feedback.trigger(.keypadKey)
        XCTAssertEqual(audioSpy.playedEvents.count, 3)
    }
}
