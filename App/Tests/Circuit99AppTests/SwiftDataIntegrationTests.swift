import XCTest
@testable import Circuit99
import Circuit99Engine

final class SwiftDataIntegrationTests: XCTestCase {
    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Circuit99SwiftDataTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @MainActor
    func testRestartPersistenceSavesCompletionBestStarsFloor02UnlockAttemptLogAndClearsSnapshot() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let storeURL = tempDir.appendingPathComponent("circuit99.store", isDirectory: false)

        do {
            let controller = PersistenceController(inMemory: false, storeURL: storeURL)
            XCTAssertNil(controller.persistenceError)
            XCTAssertNotNil(controller.mainContext)

            let store = ProgressionStore(modelContext: controller.mainContext)
            XCTAssertEqual(store.progression.progressByFloor.count, 99)
            XCTAssertEqual(store.progression.currentTargetFloorID, 1)

            let snapshot = ActiveSessionSnapshotDTO(
                floorID: 1,
                seed: 101,
                generatorVersion: 1,
                isCanonical: true,
                currentStageIndex: 0,
                workingState: ChallengeWorkingState(
                    componentOverrides: [ComponentID(rawValue: "R1"): ComponentOverride(kind: .resistor(ohms: 8))]
                ),
                submittedAttempts: 1,
                totalIncorrectSubmissions: 1,
                highestHintTier: 1,
                isAssisted: false,
                activeElapsedSeconds: 15.5,
                completedStageIndices: []
            )
            XCTAssertTrue(store.saveActiveSnapshot(snapshot))
            XCTAssertEqual(store.activeSnapshot(forFloor: 1), snapshot)

            let firstCompletion = Date(timeIntervalSince1970: 1_700_000_100)
            XCTAssertTrue(
                store.recordCompletion(
                    floorID: 1,
                    seed: 101,
                    generatorVersion: 1,
                    submittedAttempts: 1,
                    highestHintTier: 0,
                    isAssisted: false,
                    activeElapsedSeconds: 21.0,
                    earnedStars: 3,
                    completedAt: firstCompletion
                )
            )
            XCTAssertNil(store.activeSnapshot)
            XCTAssertNil(store.activeSnapshot(forFloor: 1))
            XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 3)
            XCTAssertEqual(store.progression.progressByFloor[2]?.isUnlocked, true)
            XCTAssertEqual(store.progression.currentTargetFloorID, 2)

            // Replay Floor 01 with lower stars; bestStars must stay 3.
            let replayCompletion = Date(timeIntervalSince1970: 1_700_000_500)
            XCTAssertTrue(
                store.recordCompletion(
                    floorID: 1,
                    seed: 202,
                    generatorVersion: 1,
                    submittedAttempts: 4,
                    highestHintTier: 3,
                    isAssisted: true,
                    activeElapsedSeconds: 50.0,
                    earnedStars: 1,
                    completedAt: replayCompletion
                )
            )
            XCTAssertEqual(store.progression.progressByFloor[1]?.bestStars, 3)
            XCTAssertEqual(store.progression.progressByFloor[1]?.attemptCount, 2)
            XCTAssertEqual(store.recentAttempts.count, 2)
        }

        // Re-instantiate container & store from the same on-disk URL to verify durable restart persistence.
        let reloadedController = PersistenceController(inMemory: false, storeURL: storeURL)
        XCTAssertNil(reloadedController.persistenceError)
        let reloadedStore = ProgressionStore(modelContext: reloadedController.mainContext)

        XCTAssertEqual(reloadedStore.progression.progressByFloor.count, 99)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[1]?.isCompleted, true)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[1]?.bestStars, 3)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[1]?.attemptCount, 2)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[2]?.isUnlocked, true)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[2]?.isCompleted, false)
        XCTAssertEqual(reloadedStore.progression.progressByFloor[3]?.isUnlocked, false)
        XCTAssertEqual(reloadedStore.progression.currentTargetFloorID, 2)
        XCTAssertEqual(reloadedStore.progression.floorsDiscoveredCount, 1)
        XCTAssertEqual(reloadedStore.attempts(forFloor: 1).count, 2)
        XCTAssertNil(reloadedStore.activeSnapshot)
    }

    @MainActor
    func testRestartPersistenceRestoresMidFloor10ActiveSnapshot() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let storeURL = tempDir.appendingPathComponent("circuit99.store", isDirectory: false)

        let rLamp = ComponentID(rawValue: "R_lamp")
        let rCtrl = ComponentID(rawValue: "R_ctrl")
        let sBranch = ComponentID(rawValue: "S_branch")
        let snapshot = ActiveSessionSnapshotDTO(
            floorID: 10,
            seed: 777_888_999,
            generatorVersion: 1,
            isCanonical: true,
            currentStageIndex: 1,
            workingState: ChallengeWorkingState(
                componentOverrides: [
                    rLamp: ComponentOverride(kind: .resistor(ohms: 8.0), faultState: .nominal),
                    rCtrl: ComponentOverride(kind: .resistor(ohms: 16.0), faultState: .nominal)
                ],
                lockedComponentIDs: [rLamp],
                selectedSlotID: sBranch,
                numericalInput: "4.50"
            ),
            submittedAttempts: 2,
            totalIncorrectSubmissions: 1,
            highestHintTier: 1,
            isAssisted: false,
            activeElapsedSeconds: 64.25,
            completedStageIndices: [0],
            updatedAt: Date(timeIntervalSince1970: 1_700_300_000)
        )

        do {
            let controller = PersistenceController(inMemory: false, storeURL: storeURL)
            let store = ProgressionStore(modelContext: controller.mainContext)
            XCTAssertTrue(store.saveActiveSnapshot(snapshot))
        }

        let reloadedController = PersistenceController(inMemory: false, storeURL: storeURL)
        let reloadedStore = ProgressionStore(modelContext: reloadedController.mainContext)

        XCTAssertEqual(reloadedStore.activeSnapshot, snapshot)
        XCTAssertEqual(reloadedStore.activeSnapshot(forFloor: 10), snapshot)
        XCTAssertEqual(reloadedStore.activeSnapshot(forFloor: 10)?.currentStageIndex, 1)
        XCTAssertEqual(reloadedStore.activeSnapshot(forFloor: 10)?.completedStageIndices, [0])
        XCTAssertEqual(reloadedStore.activeSnapshot(forFloor: 10)?.workingState.lockedComponentIDs, [rLamp])
    }

    @MainActor
    func testSettingsPersistenceAndResetAllProgressAcrossRestart() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let storeURL = tempDir.appendingPathComponent("circuit99.store", isDirectory: false)

        let customSettings = PlayerSettingsDTO(
            soundEnabled: false,
            hapticsEnabled: false,
            showTimer: false,
            reduceMotionOverride: true
        )

        do {
            let controller = PersistenceController(inMemory: false, storeURL: storeURL)
            let store = ProgressionStore(modelContext: controller.mainContext)
            XCTAssertTrue(store.updateSettings(customSettings))
            XCTAssertTrue(
                store.recordCompletion(
                    floorID: 1,
                    seed: 1,
                    generatorVersion: 1,
                    submittedAttempts: 1,
                    highestHintTier: 0,
                    isAssisted: false,
                    activeElapsedSeconds: 10,
                    earnedStars: 3
                )
            )
            let snapshot = ActiveSessionSnapshotDTO(
                floorID: 2,
                seed: 2,
                generatorVersion: 1,
                isCanonical: true,
                currentStageIndex: 0,
                workingState: ChallengeWorkingState(numericalInput: "10"),
                submittedAttempts: 0,
                totalIncorrectSubmissions: 0,
                highestHintTier: 0,
                isAssisted: false,
                activeElapsedSeconds: 5,
                completedStageIndices: []
            )
            XCTAssertTrue(store.saveActiveSnapshot(snapshot))
        }

        do {
            let controller = PersistenceController(inMemory: false, storeURL: storeURL)
            let store = ProgressionStore(modelContext: controller.mainContext)
            XCTAssertEqual(store.settings, customSettings)
            XCTAssertEqual(store.progression.floorsDiscoveredCount, 1)
            XCTAssertNotNil(store.activeSnapshot(forFloor: 2))

            XCTAssertTrue(store.resetAllProgress())
            XCTAssertEqual(store.progression.floorsDiscoveredCount, 0)
            XCTAssertEqual(store.progression.currentTargetFloorID, 1)
            XCTAssertEqual(store.progression.progressByFloor[1]?.isUnlocked, true)
            XCTAssertEqual(store.progression.progressByFloor[1]?.isCompleted, false)
            XCTAssertEqual(store.progression.progressByFloor[2]?.isUnlocked, false)
            XCTAssertTrue(store.recentAttempts.isEmpty)
            XCTAssertNil(store.activeSnapshot)
            XCTAssertEqual(store.settings, customSettings)
        }

        let finalController = PersistenceController(inMemory: false, storeURL: storeURL)
        let finalStore = ProgressionStore(modelContext: finalController.mainContext)
        XCTAssertEqual(finalStore.progression.floorsDiscoveredCount, 0)
        XCTAssertEqual(finalStore.progression.progressByFloor[2]?.isUnlocked, false)
        XCTAssertTrue(finalStore.recentAttempts.isEmpty)
        XCTAssertNil(finalStore.activeSnapshot)
        XCTAssertEqual(finalStore.settings, customSettings)

        XCTAssertTrue(finalStore.resetAllProgress(resetSettings: true))
        XCTAssertEqual(finalStore.settings, PlayerSettingsDTO())
    }

    @MainActor
    func testCorruptStoreSurfacesNonDestructiveErrorAndExplicitRecovery() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let storeURL = tempDir.appendingPathComponent("corrupt.store", isDirectory: false)
        let corruptPayload = Data("CIRCUIT99_CORRUPT_STORE_DO_NOT_DELETE".utf8)
        try corruptPayload.write(to: storeURL)

        let controller = PersistenceController(inMemory: false, storeURL: storeURL)
        XCTAssertNil(controller.container)
        XCTAssertNotNil(controller.persistenceError)
        XCTAssertTrue(controller.needsRecoveryAction)
        XCTAssertFalse(controller.isUsingTemporaryFallback)

        // Corrupt file must remain untouched on disk after failed init.
        XCTAssertTrue(FileManager.default.fileExists(atPath: storeURL.path))
        XCTAssertEqual(try Data(contentsOf: storeURL), corruptPayload)

        // Retry still surfaces error without deleting the file.
        controller.retryLoad()
        XCTAssertNil(controller.container)
        XCTAssertNotNil(controller.persistenceError)
        XCTAssertEqual(try Data(contentsOf: storeURL), corruptPayload)

        // Temporary fallback allows playing without erasing user's disk file.
        controller.useTemporaryInMemoryFallback()
        XCTAssertNotNil(controller.container)
        XCTAssertTrue(controller.isUsingTemporaryFallback)
        XCTAssertNil(controller.persistenceError)
        XCTAssertEqual(try Data(contentsOf: storeURL), corruptPayload)

        let fallbackStore = ProgressionStore(modelContext: controller.mainContext)
        XCTAssertEqual(fallbackStore.progression.progressByFloor.count, 99)
        XCTAssertTrue(
            fallbackStore.recordCompletion(
                floorID: 1,
                seed: 1,
                generatorVersion: 1,
                submittedAttempts: 1,
                highestHintTier: 0,
                isAssisted: false,
                activeElapsedSeconds: 10,
                earnedStars: 3
            )
        )

        // Only explicit user-confirmed reset deletes and recreates the disk store.
        controller.userConfirmedResetStore()
        XCTAssertNotNil(controller.container)
        XCTAssertFalse(controller.isUsingTemporaryFallback)
        XCTAssertNil(controller.persistenceError)

        let resetStore = ProgressionStore(modelContext: controller.mainContext)
        XCTAssertEqual(resetStore.progression.floorsDiscoveredCount, 0)
        XCTAssertEqual(resetStore.progression.currentTargetFloorID, 1)
    }
}
