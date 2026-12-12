import Foundation
import Circuit99Engine

enum PersistenceMappingError: Error, Equatable, LocalizedError, Sendable {
    case invalidWorkingStateData
    case invalidCompletedStagesData

    var errorDescription: String? {
        switch self {
        case .invalidWorkingStateData:
            return "Saved challenge working state could not be decoded."
        case .invalidCompletedStagesData:
            return "Saved stage completion data could not be decoded."
        }
    }
}

enum PersistenceMapper {
    static let defaultSettingsID = "default"

    static func toDTO(_ record: SchemaV1.FloorProgressRecord) -> FloorProgressDTO {
        FloorProgressDTO(
            floorID: record.floorID,
            isUnlocked: record.isUnlocked,
            isCompleted: record.isCompleted,
            bestStars: record.bestStars,
            attemptCount: record.attemptCount,
            firstCompletedAt: record.firstCompletedAt,
            lastPlayedAt: record.lastPlayedAt
        )
    }

    static func makeRecord(from dto: FloorProgressDTO) -> SchemaV1.FloorProgressRecord {
        SchemaV1.FloorProgressRecord(
            floorID: dto.floorID,
            isUnlocked: dto.isUnlocked,
            isCompleted: dto.isCompleted,
            bestStars: dto.bestStars,
            attemptCount: dto.attemptCount,
            firstCompletedAt: dto.firstCompletedAt,
            lastPlayedAt: dto.lastPlayedAt
        )
    }

    static func apply(_ dto: FloorProgressDTO, to record: SchemaV1.FloorProgressRecord) {
        record.isUnlocked = dto.isUnlocked
        record.isCompleted = dto.isCompleted
        record.bestStars = dto.bestStars
        record.attemptCount = dto.attemptCount
        record.firstCompletedAt = dto.firstCompletedAt
        record.lastPlayedAt = dto.lastPlayedAt
    }

    static func toDTO(_ record: SchemaV1.ChallengeAttemptRecord) -> ChallengeAttemptDTO {
        ChallengeAttemptDTO(
            id: record.id,
            floorID: record.floorID,
            seed: record.seed,
            generatorVersion: record.generatorVersion,
            submittedAttempts: record.submittedAttempts,
            highestHintTier: record.highestHintTier,
            isAssisted: record.isAssisted,
            activeElapsedSeconds: record.activeElapsedSeconds,
            earnedStars: record.earnedStars,
            completedAt: record.completedAt
        )
    }

    static func makeRecord(from dto: ChallengeAttemptDTO) -> SchemaV1.ChallengeAttemptRecord {
        SchemaV1.ChallengeAttemptRecord(
            id: dto.id,
            floorID: dto.floorID,
            seed: dto.seed,
            generatorVersion: dto.generatorVersion,
            submittedAttempts: dto.submittedAttempts,
            highestHintTier: dto.highestHintTier,
            isAssisted: dto.isAssisted,
            activeElapsedSeconds: dto.activeElapsedSeconds,
            earnedStars: dto.earnedStars,
            completedAt: dto.completedAt
        )
    }

    static func toDTO(_ record: SchemaV1.ActiveSessionSnapshotRecord) throws -> ActiveSessionSnapshotDTO {
        let workingState = try decodeWorkingState(from: record.workingStateData)
        let completedStageIndices = try decodeCompletedStageIndices(from: record.completedStageIndicesData)

        return ActiveSessionSnapshotDTO(
            floorID: record.floorID,
            seed: record.seed,
            generatorVersion: record.generatorVersion,
            isCanonical: record.isCanonical,
            currentStageIndex: record.currentStageIndex,
            workingState: workingState,
            submittedAttempts: record.submittedAttempts,
            totalIncorrectSubmissions: record.totalIncorrectSubmissions,
            highestHintTier: record.highestHintTier,
            isAssisted: record.isAssisted,
            activeElapsedSeconds: record.activeElapsedSeconds,
            completedStageIndices: completedStageIndices,
            updatedAt: record.updatedAt
        )
    }

    static func makeRecord(from dto: ActiveSessionSnapshotDTO) throws -> SchemaV1.ActiveSessionSnapshotRecord {
        let workingStateData = try encodeWorkingState(dto.workingState)
        let completedStagesData = try encodeCompletedStageIndices(dto.completedStageIndices)

        return SchemaV1.ActiveSessionSnapshotRecord(
            floorID: dto.floorID,
            seed: dto.seed,
            generatorVersion: dto.generatorVersion,
            isCanonical: dto.isCanonical,
            currentStageIndex: dto.currentStageIndex,
            workingStateData: workingStateData,
            submittedAttempts: dto.submittedAttempts,
            totalIncorrectSubmissions: dto.totalIncorrectSubmissions,
            highestHintTier: dto.highestHintTier,
            isAssisted: dto.isAssisted,
            activeElapsedSeconds: dto.activeElapsedSeconds,
            completedStageIndicesData: completedStagesData,
            updatedAt: dto.updatedAt
        )
    }

    static func apply(_ dto: ActiveSessionSnapshotDTO, to record: SchemaV1.ActiveSessionSnapshotRecord) throws {
        let workingStateData = try encodeWorkingState(dto.workingState)
        let completedStagesData = try encodeCompletedStageIndices(dto.completedStageIndices)

        record.seed = dto.seed
        record.generatorVersion = dto.generatorVersion
        record.isCanonical = dto.isCanonical
        record.currentStageIndex = dto.currentStageIndex
        record.workingStateData = workingStateData
        record.submittedAttempts = dto.submittedAttempts
        record.totalIncorrectSubmissions = dto.totalIncorrectSubmissions
        record.highestHintTier = dto.highestHintTier
        record.isAssisted = dto.isAssisted
        record.activeElapsedSeconds = dto.activeElapsedSeconds
        record.completedStageIndicesData = completedStagesData
        record.updatedAt = dto.updatedAt
    }

    static func toDTO(_ record: SchemaV1.PlayerSettingsRecord) -> PlayerSettingsDTO {
        PlayerSettingsDTO(
            soundEnabled: record.soundEnabled,
            hapticsEnabled: record.hapticsEnabled,
            showTimer: record.showTimer,
            reduceMotionOverride: record.reduceMotionOverride
        )
    }

    static func makeRecord(
        from dto: PlayerSettingsDTO,
        id: String = defaultSettingsID,
        updatedAt: Date = Date()
    ) -> SchemaV1.PlayerSettingsRecord {
        SchemaV1.PlayerSettingsRecord(
            id: id,
            soundEnabled: dto.soundEnabled,
            hapticsEnabled: dto.hapticsEnabled,
            showTimer: dto.showTimer,
            reduceMotionOverride: dto.reduceMotionOverride,
            updatedAt: updatedAt
        )
    }

    static func apply(
        _ dto: PlayerSettingsDTO,
        to record: SchemaV1.PlayerSettingsRecord,
        updatedAt: Date = Date()
    ) {
        record.soundEnabled = dto.soundEnabled
        record.hapticsEnabled = dto.hapticsEnabled
        record.showTimer = dto.showTimer
        record.reduceMotionOverride = dto.reduceMotionOverride
        record.updatedAt = updatedAt
    }

    static func encodeWorkingState(_ workingState: ChallengeWorkingState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(workingState)
    }

    static func decodeWorkingState(from data: Data) throws -> ChallengeWorkingState {
        do {
            return try JSONDecoder().decode(ChallengeWorkingState.self, from: data)
        } catch {
            throw PersistenceMappingError.invalidWorkingStateData
        }
    }

    static func encodeCompletedStageIndices(_ indices: Set<Int>) throws -> Data {
        let sorted = indices.sorted()
        return try JSONEncoder().encode(sorted)
    }

    static func decodeCompletedStageIndices(from data: Data) throws -> Set<Int> {
        do {
            let decoded = try JSONDecoder().decode([Int].self, from: data)
            return Set(decoded)
        } catch {
            throw PersistenceMappingError.invalidCompletedStagesData
        }
    }
}
