import Foundation
import Observation
import SwiftData
import Circuit99Engine

@MainActor
@Observable
final class ProgressionStore {
    private(set) var progression: ProgressionState = ProgressionState()
    private(set) var settings: PlayerSettingsDTO = PlayerSettingsDTO()
    private(set) var activeSnapshot: ActiveSessionSnapshotDTO?
    private(set) var snapshotsByFloor: [Int: ActiveSessionSnapshotDTO] = [:]
    private(set) var recentAttempts: [ChallengeAttemptDTO] = []
    var saveErrorMessage: String?

    private var modelContext: ModelContext?

    init(modelContext: ModelContext? = nil) {
        self.modelContext = modelContext
        if modelContext != nil {
            load()
        }
    }

    func attach(modelContext: ModelContext?) {
        self.modelContext = modelContext
        if modelContext != nil {
            load()
        } else {
            progression = ProgressionState()
            settings = PlayerSettingsDTO()
            activeSnapshot = nil
            snapshotsByFloor = [:]
            recentAttempts = []
        }
    }

    func load() {
        guard let context = modelContext else {
            return
        }

        do {
            let seededAny = try ensureInitialSeedRecords(in: context)
            if seededAny && context.hasChanges {
                try context.save()
            }

            let progressDescriptor = FetchDescriptor<SchemaV1.FloorProgressRecord>(
                sortBy: [SortDescriptor(\.floorID, order: .forward)]
            )
            let progressRecords = try context.fetch(progressDescriptor)
            var mappedProgress: [Int: FloorProgressDTO] = [:]
            mappedProgress.reserveCapacity(progressRecords.count)
            for record in progressRecords {
                mappedProgress[record.floorID] = PersistenceMapper.toDTO(record)
            }
            self.progression = ProgressionState(progressByFloor: mappedProgress)

            let defaultID = PersistenceMapper.defaultSettingsID
            let settingsDescriptor = FetchDescriptor<SchemaV1.PlayerSettingsRecord>(
                predicate: #Predicate { $0.id == defaultID }
            )
            if let settingsRecord = try context.fetch(settingsDescriptor).first {
                self.settings = PersistenceMapper.toDTO(settingsRecord)
            } else {
                self.settings = PlayerSettingsDTO()
            }

            let snapshotDescriptor = FetchDescriptor<SchemaV1.ActiveSessionSnapshotRecord>(
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            )
            let snapshotRecords = try context.fetch(snapshotDescriptor)
            var loadedSnapshotsByFloor: [Int: ActiveSessionSnapshotDTO] = [:]
            var latestSnapshot: ActiveSessionSnapshotDTO?
            var decodeErrorMessage: String?

            for record in snapshotRecords {
                do {
                    let dto = try PersistenceMapper.toDTO(record)
                    loadedSnapshotsByFloor[dto.floorID] = dto
                    if latestSnapshot == nil {
                        latestSnapshot = dto
                    }
                } catch {
                    decodeErrorMessage = error.localizedDescription
                }
            }
            self.snapshotsByFloor = loadedSnapshotsByFloor
            self.activeSnapshot = latestSnapshot

            let attemptDescriptor = FetchDescriptor<SchemaV1.ChallengeAttemptRecord>(
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
            )
            let attemptRecords = try context.fetch(attemptDescriptor)
            self.recentAttempts = attemptRecords.map(PersistenceMapper.toDTO)

            self.saveErrorMessage = decodeErrorMessage
        } catch {
            self.saveErrorMessage = "Could not load saved progress (\(error.localizedDescription))."
        }
    }

    func activeSnapshot(forFloor floorID: Int) -> ActiveSessionSnapshotDTO? {
        snapshotsByFloor[floorID]
    }

    func attempts(forFloor floorID: Int) -> [ChallengeAttemptDTO] {
        recentAttempts.filter { $0.floorID == floorID }
    }

    @discardableResult
    func recordCompletion(
        session: ChallengeSessionState,
        earnedStars: Int,
        completedAt: Date = Date()
    ) -> Bool {
        recordCompletion(
            floorID: session.instance.floorID,
            seed: session.instance.seed,
            generatorVersion: session.instance.generatorVersion,
            submittedAttempts: session.submittedAttempts,
            highestHintTier: session.highestHintTierRevealed,
            isAssisted: session.isAssisted,
            activeElapsedSeconds: session.activeElapsedSeconds,
            earnedStars: earnedStars,
            completedAt: completedAt
        )
    }

    @discardableResult
    func recordCompletion(
        floorID: Int,
        seed: UInt64,
        generatorVersion: Int,
        submittedAttempts: Int,
        highestHintTier: Int,
        isAssisted: Bool,
        activeElapsedSeconds: Double,
        earnedStars: Int,
        completedAt: Date = Date()
    ) -> Bool {
        guard (1...ProgressionState.prototypePlayableCap).contains(floorID) else {
            saveErrorMessage = "Floor \(floorID) is outside the active prototype range."
            return false
        }

        let clampedStars = min(max(earnedStars, 1), 3)
        let attemptDTO = ChallengeAttemptDTO(
            floorID: floorID,
            seed: seed,
            generatorVersion: generatorVersion,
            submittedAttempts: max(1, submittedAttempts),
            highestHintTier: max(0, highestHintTier),
            isAssisted: isAssisted,
            activeElapsedSeconds: max(0, activeElapsedSeconds),
            earnedStars: clampedStars,
            completedAt: completedAt
        )

        guard let context = modelContext else {
            applyInMemoryCompletion(floorID: floorID, earnedStars: clampedStars, attempt: attemptDTO, completedAt: completedAt)
            saveErrorMessage = "Save store unavailable; progress applies to this session only."
            return false
        }

        do {
            _ = try ensureInitialSeedRecords(in: context)

            let currentFloorID = floorID
            let currentDescriptor = FetchDescriptor<SchemaV1.FloorProgressRecord>(
                predicate: #Predicate { $0.floorID == currentFloorID }
            )
            let currentRecord: SchemaV1.FloorProgressRecord
            if let existing = try context.fetch(currentDescriptor).first {
                currentRecord = existing
            } else {
                currentRecord = SchemaV1.FloorProgressRecord(floorID: floorID, isUnlocked: true)
                context.insert(currentRecord)
            }

            currentRecord.isUnlocked = true
            currentRecord.isCompleted = true
            currentRecord.bestStars = max(currentRecord.bestStars, clampedStars)
            currentRecord.attemptCount += 1
            if currentRecord.firstCompletedAt == nil {
                currentRecord.firstCompletedAt = completedAt
            }
            currentRecord.lastPlayedAt = completedAt

            if floorID < ProgressionState.prototypePlayableCap {
                let nextFloorID = floorID + 1
                let nextDescriptor = FetchDescriptor<SchemaV1.FloorProgressRecord>(
                    predicate: #Predicate { $0.floorID == nextFloorID }
                )
                if let nextRecord = try context.fetch(nextDescriptor).first {
                    nextRecord.isUnlocked = true
                } else {
                    context.insert(SchemaV1.FloorProgressRecord(floorID: nextFloorID, isUnlocked: true))
                }
            }

            context.insert(PersistenceMapper.makeRecord(from: attemptDTO))

            let snapshotDescriptor = FetchDescriptor<SchemaV1.ActiveSessionSnapshotRecord>(
                predicate: #Predicate { $0.floorID == currentFloorID }
            )
            for snapshot in try context.fetch(snapshotDescriptor) {
                context.delete(snapshot)
            }

            try context.save()

            applyInMemoryCompletion(floorID: floorID, earnedStars: clampedStars, attempt: attemptDTO, completedAt: completedAt)
            saveErrorMessage = nil
            return true
        } catch {
            context.rollback()
            saveErrorMessage = "Could not save floor completion (\(error.localizedDescription))."
            return false
        }
    }

    @discardableResult
    func saveActiveSnapshot(_ snapshot: ActiveSessionSnapshotDTO) -> Bool {
        guard let context = modelContext else {
            snapshotsByFloor[snapshot.floorID] = snapshot
            activeSnapshot = snapshot
            saveErrorMessage = "Save store unavailable; snapshot kept in memory only."
            return false
        }

        do {
            let targetFloorID = snapshot.floorID
            let descriptor = FetchDescriptor<SchemaV1.ActiveSessionSnapshotRecord>(
                predicate: #Predicate { $0.floorID == targetFloorID }
            )
            if let existing = try context.fetch(descriptor).first {
                try PersistenceMapper.apply(snapshot, to: existing)
            } else {
                let record = try PersistenceMapper.makeRecord(from: snapshot)
                context.insert(record)
            }

            try context.save()

            snapshotsByFloor[snapshot.floorID] = snapshot
            recomputeMostRecentSnapshot()
            saveErrorMessage = nil
            return true
        } catch {
            context.rollback()
            saveErrorMessage = "Could not save challenge progress (\(error.localizedDescription))."
            return false
        }
    }

    @discardableResult
    func clearActiveSnapshot(forFloor floorID: Int) -> Bool {
        guard let context = modelContext else {
            snapshotsByFloor.removeValue(forKey: floorID)
            recomputeMostRecentSnapshot()
            return false
        }

        do {
            let targetFloorID = floorID
            let descriptor = FetchDescriptor<SchemaV1.ActiveSessionSnapshotRecord>(
                predicate: #Predicate { $0.floorID == targetFloorID }
            )
            let matches = try context.fetch(descriptor)
            for record in matches {
                context.delete(record)
            }
            if context.hasChanges {
                try context.save()
            }

            snapshotsByFloor.removeValue(forKey: floorID)
            recomputeMostRecentSnapshot()
            saveErrorMessage = nil
            return true
        } catch {
            context.rollback()
            saveErrorMessage = "Could not clear saved snapshot (\(error.localizedDescription))."
            return false
        }
    }

    @discardableResult
    func updateSettings(_ newSettings: PlayerSettingsDTO) -> Bool {
        guard let context = modelContext else {
            settings = newSettings
            saveErrorMessage = "Save store unavailable; settings apply to this session only."
            return false
        }

        do {
            let defaultID = PersistenceMapper.defaultSettingsID
            let descriptor = FetchDescriptor<SchemaV1.PlayerSettingsRecord>(
                predicate: #Predicate { $0.id == defaultID }
            )
            if let existing = try context.fetch(descriptor).first {
                PersistenceMapper.apply(newSettings, to: existing)
            } else {
                context.insert(PersistenceMapper.makeRecord(from: newSettings))
            }

            try context.save()
            settings = newSettings
            saveErrorMessage = nil
            return true
        } catch {
            context.rollback()
            saveErrorMessage = "Could not save settings (\(error.localizedDescription))."
            return false
        }
    }

    @discardableResult
    func resetAllProgress(resetSettings: Bool = false) -> Bool {
        guard let context = modelContext else {
            progression = ProgressionState()
            snapshotsByFloor = [:]
            activeSnapshot = nil
            recentAttempts = []
            if resetSettings {
                settings = PlayerSettingsDTO()
            }
            return false
        }

        do {
            let progressRecords = try context.fetch(FetchDescriptor<SchemaV1.FloorProgressRecord>())
            var seenFloors = Set<Int>()
            for record in progressRecords {
                seenFloors.insert(record.floorID)
                record.isUnlocked = (record.floorID == 1)
                record.isCompleted = false
                record.bestStars = 0
                record.attemptCount = 0
                record.firstCompletedAt = nil
                record.lastPlayedAt = nil
            }
            for floorID in 1...ProgressionState.totalTowerFloors where !seenFloors.contains(floorID) {
                context.insert(
                    SchemaV1.FloorProgressRecord(
                        floorID: floorID,
                        isUnlocked: floorID == 1
                    )
                )
            }

            let attempts = try context.fetch(FetchDescriptor<SchemaV1.ChallengeAttemptRecord>())
            for attempt in attempts {
                context.delete(attempt)
            }

            let snapshots = try context.fetch(FetchDescriptor<SchemaV1.ActiveSessionSnapshotRecord>())
            for snapshot in snapshots {
                context.delete(snapshot)
            }

            if resetSettings {
                let defaults = PlayerSettingsDTO()
                let defaultID = PersistenceMapper.defaultSettingsID
                let settingsDescriptor = FetchDescriptor<SchemaV1.PlayerSettingsRecord>(
                    predicate: #Predicate { $0.id == defaultID }
                )
                if let record = try context.fetch(settingsDescriptor).first {
                    PersistenceMapper.apply(defaults, to: record)
                } else {
                    context.insert(PersistenceMapper.makeRecord(from: defaults))
                }
                settings = defaults
            }

            try context.save()

            progression = ProgressionState()
            snapshotsByFloor = [:]
            activeSnapshot = nil
            recentAttempts = []
            saveErrorMessage = nil
            return true
        } catch {
            context.rollback()
            saveErrorMessage = "Could not reset progress (\(error.localizedDescription))."
            return false
        }
    }

    func clearSaveError() {
        saveErrorMessage = nil
    }

    private func ensureInitialSeedRecords(in context: ModelContext) throws -> Bool {
        var didInsert = false

        let existingProgress = try context.fetch(FetchDescriptor<SchemaV1.FloorProgressRecord>())
        let existingFloorIDs = Set(existingProgress.map(\.floorID))
        for floorID in 1...ProgressionState.totalTowerFloors where !existingFloorIDs.contains(floorID) {
            context.insert(
                SchemaV1.FloorProgressRecord(
                    floorID: floorID,
                    isUnlocked: floorID == 1
                )
            )
            didInsert = true
        }

        let defaultID = PersistenceMapper.defaultSettingsID
        let settingsFetch = FetchDescriptor<SchemaV1.PlayerSettingsRecord>(
            predicate: #Predicate { $0.id == defaultID }
        )
        if try context.fetch(settingsFetch).isEmpty {
            context.insert(PersistenceMapper.makeRecord(from: PlayerSettingsDTO()))
            didInsert = true
        }

        return didInsert
    }

    private func applyInMemoryCompletion(
        floorID: Int,
        earnedStars: Int,
        attempt: ChallengeAttemptDTO,
        completedAt: Date
    ) {
        var updatedMap = progression.progressByFloor
        let existing = updatedMap[floorID] ?? FloorProgressDTO(floorID: floorID, isUnlocked: true)
        updatedMap[floorID] = FloorProgressDTO(
            floorID: floorID,
            isUnlocked: true,
            isCompleted: true,
            bestStars: max(existing.bestStars, earnedStars),
            attemptCount: existing.attemptCount + 1,
            firstCompletedAt: existing.firstCompletedAt ?? completedAt,
            lastPlayedAt: completedAt
        )

        if floorID < ProgressionState.prototypePlayableCap {
            let nextID = floorID + 1
            var nextEntry = updatedMap[nextID] ?? FloorProgressDTO(floorID: nextID, isUnlocked: true)
            nextEntry.isUnlocked = true
            updatedMap[nextID] = nextEntry
        }

        progression = ProgressionState(progressByFloor: updatedMap)
        recentAttempts.insert(attempt, at: 0)
        snapshotsByFloor.removeValue(forKey: floorID)
        recomputeMostRecentSnapshot()
    }

    private func recomputeMostRecentSnapshot() {
        activeSnapshot = snapshotsByFloor.values.max { lhs, rhs in
            lhs.updatedAt < rhs.updatedAt
        }
    }
}
