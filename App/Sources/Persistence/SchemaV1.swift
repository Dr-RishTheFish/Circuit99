import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            FloorProgressRecord.self,
            ChallengeAttemptRecord.self,
            ActiveSessionSnapshotRecord.self,
            PlayerSettingsRecord.self
        ]
    }

    @Model
    final class FloorProgressRecord {
        @Attribute(.unique) var floorID: Int
        var isUnlocked: Bool
        var isCompleted: Bool
        var bestStars: Int
        var attemptCount: Int
        var firstCompletedAt: Date?
        var lastPlayedAt: Date?

        init(
            floorID: Int,
            isUnlocked: Bool,
            isCompleted: Bool = false,
            bestStars: Int = 0,
            attemptCount: Int = 0,
            firstCompletedAt: Date? = nil,
            lastPlayedAt: Date? = nil
        ) {
            self.floorID = floorID
            self.isUnlocked = isUnlocked
            self.isCompleted = isCompleted
            self.bestStars = bestStars
            self.attemptCount = attemptCount
            self.firstCompletedAt = firstCompletedAt
            self.lastPlayedAt = lastPlayedAt
        }
    }

    @Model
    final class ChallengeAttemptRecord {
        @Attribute(.unique) var id: UUID
        var floorID: Int
        var seed: UInt64
        var generatorVersion: Int
        var submittedAttempts: Int
        var highestHintTier: Int
        var isAssisted: Bool
        var activeElapsedSeconds: Double
        var earnedStars: Int
        var completedAt: Date

        init(
            id: UUID = UUID(),
            floorID: Int,
            seed: UInt64,
            generatorVersion: Int,
            submittedAttempts: Int,
            highestHintTier: Int,
            isAssisted: Bool,
            activeElapsedSeconds: Double,
            earnedStars: Int,
            completedAt: Date = Date()
        ) {
            self.id = id
            self.floorID = floorID
            self.seed = seed
            self.generatorVersion = generatorVersion
            self.submittedAttempts = submittedAttempts
            self.highestHintTier = highestHintTier
            self.isAssisted = isAssisted
            self.activeElapsedSeconds = activeElapsedSeconds
            self.earnedStars = earnedStars
            self.completedAt = completedAt
        }
    }

    @Model
    final class ActiveSessionSnapshotRecord {
        @Attribute(.unique) var floorID: Int
        var seed: UInt64
        var generatorVersion: Int
        var isCanonical: Bool
        var currentStageIndex: Int
        var workingStateData: Data
        var submittedAttempts: Int
        var totalIncorrectSubmissions: Int
        var highestHintTier: Int
        var isAssisted: Bool
        var activeElapsedSeconds: Double
        var completedStageIndicesData: Data
        var updatedAt: Date

        init(
            floorID: Int,
            seed: UInt64,
            generatorVersion: Int,
            isCanonical: Bool,
            currentStageIndex: Int,
            workingStateData: Data,
            submittedAttempts: Int,
            totalIncorrectSubmissions: Int,
            highestHintTier: Int,
            isAssisted: Bool,
            activeElapsedSeconds: Double,
            completedStageIndicesData: Data,
            updatedAt: Date = Date()
        ) {
            self.floorID = floorID
            self.seed = seed
            self.generatorVersion = generatorVersion
            self.isCanonical = isCanonical
            self.currentStageIndex = currentStageIndex
            self.workingStateData = workingStateData
            self.submittedAttempts = submittedAttempts
            self.totalIncorrectSubmissions = totalIncorrectSubmissions
            self.highestHintTier = highestHintTier
            self.isAssisted = isAssisted
            self.activeElapsedSeconds = activeElapsedSeconds
            self.completedStageIndicesData = completedStageIndicesData
            self.updatedAt = updatedAt
        }
    }

    @Model
    final class PlayerSettingsRecord {
        @Attribute(.unique) var id: String = "default"
        var soundEnabled: Bool
        var hapticsEnabled: Bool
        var showTimer: Bool
        var reduceMotionOverride: Bool
        var updatedAt: Date

        init(
            id: String = "default",
            soundEnabled: Bool = true,
            hapticsEnabled: Bool = true,
            showTimer: Bool = true,
            reduceMotionOverride: Bool = false,
            updatedAt: Date = Date()
        ) {
            self.id = id
            self.soundEnabled = soundEnabled
            self.hapticsEnabled = hapticsEnabled
            self.showTimer = showTimer
            self.reduceMotionOverride = reduceMotionOverride
            self.updatedAt = updatedAt
        }
    }
}

typealias FloorProgressRecord = SchemaV1.FloorProgressRecord
typealias ChallengeAttemptRecord = SchemaV1.ChallengeAttemptRecord
typealias ActiveSessionSnapshotRecord = SchemaV1.ActiveSessionSnapshotRecord
typealias PlayerSettingsRecord = SchemaV1.PlayerSettingsRecord
