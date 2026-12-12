import XCTest
@testable import Circuit99
import Circuit99Engine

final class PersistenceMapperTests: XCTestCase {
    func testFloorProgressRoundTripAndApply() {
        let firstDate = Date(timeIntervalSince1970: 1_700_000_000)
        let lastDate = Date(timeIntervalSince1970: 1_700_005_000)
        let dto = FloorProgressDTO(
            floorID: 4,
            isUnlocked: true,
            isCompleted: true,
            bestStars: 3,
            attemptCount: 2,
            firstCompletedAt: firstDate,
            lastPlayedAt: lastDate
        )

        let record = PersistenceMapper.makeRecord(from: dto)
        XCTAssertEqual(PersistenceMapper.toDTO(record), dto)

        let updatedDTO = FloorProgressDTO(
            floorID: 4,
            isUnlocked: true,
            isCompleted: false,
            bestStars: 0,
            attemptCount: 0,
            firstCompletedAt: nil,
            lastPlayedAt: nil
        )
        PersistenceMapper.apply(updatedDTO, to: record)
        XCTAssertEqual(PersistenceMapper.toDTO(record), updatedDTO)
    }

    func testChallengeAttemptRoundTripPreservesFullUInt64Seed() {
        let completedAt = Date(timeIntervalSince1970: 1_700_123_456)
        let highBitSeed: UInt64 = 0xDEAD_BEEF_CAFE_BABE
        let dto = ChallengeAttemptDTO(
            id: UUID(),
            floorID: 9,
            seed: highBitSeed,
            generatorVersion: 2,
            submittedAttempts: 3,
            highestHintTier: 1,
            isAssisted: true,
            activeElapsedSeconds: 47.25,
            earnedStars: 1,
            completedAt: completedAt
        )

        let record = PersistenceMapper.makeRecord(from: dto)
        let mapped = PersistenceMapper.toDTO(record)
        XCTAssertEqual(mapped, dto)
        XCTAssertEqual(mapped.seed, highBitSeed)

        let maxSeedDTO = ChallengeAttemptDTO(
            floorID: 1,
            seed: UInt64.max,
            generatorVersion: 1,
            submittedAttempts: 1,
            highestHintTier: 0,
            isAssisted: false,
            activeElapsedSeconds: 12.0,
            earnedStars: 3,
            completedAt: completedAt
        )
        XCTAssertEqual(PersistenceMapper.toDTO(PersistenceMapper.makeRecord(from: maxSeedDTO)), maxSeedDTO)
    }

    func testActiveSessionSnapshotRoundTripIncludingFloor10WorkingState() throws {
        let rLamp = ComponentID(rawValue: "R_lamp")
        let rCtrl = ComponentID(rawValue: "R_ctrl")
        let sMain = ComponentID(rawValue: "S_main")
        let workingState = ChallengeWorkingState(
            componentOverrides: [
                rLamp: ComponentOverride(kind: .resistor(ohms: 8.0), faultState: .nominal),
                rCtrl: ComponentOverride(kind: .resistor(ohms: 12.0), faultState: .nominal),
                sMain: ComponentOverride(kind: .idealSwitch(isClosed: false), faultState: .openCircuit)
            ],
            lockedComponentIDs: [rLamp],
            selectedSlotID: sMain,
            numericalInput: "-12.50"
        )

        let dto = ActiveSessionSnapshotDTO(
            floorID: 10,
            seed: 9_876_543_210_123_456,
            generatorVersion: 1,
            isCanonical: false,
            currentStageIndex: 2,
            workingState: workingState,
            submittedAttempts: 5,
            totalIncorrectSubmissions: 2,
            highestHintTier: 2,
            isAssisted: false,
            activeElapsedSeconds: 93.75,
            completedStageIndices: [0, 1],
            updatedAt: Date(timeIntervalSince1970: 1_700_200_000)
        )

        let record = try PersistenceMapper.makeRecord(from: dto)
        let roundTripped = try PersistenceMapper.toDTO(record)
        XCTAssertEqual(roundTripped, dto)

        let updatedWorkingState = ChallengeWorkingState(
            componentOverrides: [rLamp: ComponentOverride(kind: .resistor(ohms: 4.0))],
            lockedComponentIDs: [rLamp, rCtrl],
            selectedSlotID: nil,
            numericalInput: "6.00"
        )
        let updatedDTO = ActiveSessionSnapshotDTO(
            floorID: 10,
            seed: 42,
            generatorVersion: 2,
            isCanonical: true,
            currentStageIndex: 2,
            workingState: updatedWorkingState,
            submittedAttempts: 6,
            totalIncorrectSubmissions: 3,
            highestHintTier: 3,
            isAssisted: true,
            activeElapsedSeconds: 101.0,
            completedStageIndices: [0, 1, 2],
            updatedAt: Date(timeIntervalSince1970: 1_700_200_500)
        )
        try PersistenceMapper.apply(updatedDTO, to: record)
        XCTAssertEqual(try PersistenceMapper.toDTO(record), updatedDTO)
    }

    func testCorruptSnapshotPayloadThrowsTypedMappingError() throws {
        let validSnapshot = ActiveSessionSnapshotDTO(
            floorID: 1,
            seed: 1,
            generatorVersion: 1,
            isCanonical: true,
            currentStageIndex: 0,
            workingState: ChallengeWorkingState(),
            submittedAttempts: 0,
            totalIncorrectSubmissions: 0,
            highestHintTier: 0,
            isAssisted: false,
            activeElapsedSeconds: 0,
            completedStageIndices: []
        )

        let corruptWorkingRecord = try PersistenceMapper.makeRecord(from: validSnapshot)
        corruptWorkingRecord.workingStateData = Data("corrupt-json".utf8)
        XCTAssertThrowsError(try PersistenceMapper.toDTO(corruptWorkingRecord)) { error in
            XCTAssertEqual(error as? PersistenceMappingError, .invalidWorkingStateData)
        }

        let corruptStagesRecord = try PersistenceMapper.makeRecord(from: validSnapshot)
        corruptStagesRecord.completedStageIndicesData = Data("corrupt-stages".utf8)
        XCTAssertThrowsError(try PersistenceMapper.toDTO(corruptStagesRecord)) { error in
            XCTAssertEqual(error as? PersistenceMappingError, .invalidCompletedStagesData)
        }
    }

    func testPlayerSettingsRoundTripAndApply() {
        let dto = PlayerSettingsDTO(
            soundEnabled: false,
            hapticsEnabled: false,
            showTimer: false,
            reduceMotionOverride: true
        )
        let record = PersistenceMapper.makeRecord(from: dto)
        XCTAssertEqual(record.id, PersistenceMapper.defaultSettingsID)
        XCTAssertEqual(PersistenceMapper.toDTO(record), dto)

        let defaults = PlayerSettingsDTO()
        PersistenceMapper.apply(defaults, to: record)
        XCTAssertEqual(PersistenceMapper.toDTO(record), defaults)
    }
}
