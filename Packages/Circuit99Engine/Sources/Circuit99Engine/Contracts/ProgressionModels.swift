import Foundation

public enum FloorStatus: Equatable, Sendable {
    case completed(bestStars: Int)
    case current
    case locked
    case futureUnavailable
}

public struct FloorProgressDTO: Identifiable, Equatable, Codable, Sendable {
    public var id: Int { floorID }
    public let floorID: Int
    public var isUnlocked: Bool
    public var isCompleted: Bool
    public var bestStars: Int
    public var attemptCount: Int
    public var firstCompletedAt: Date?
    public var lastPlayedAt: Date?

    public init(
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

public struct ChallengeAttemptDTO: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let floorID: Int
    public let seed: UInt64
    public let generatorVersion: Int
    public let submittedAttempts: Int
    public let highestHintTier: Int
    public let isAssisted: Bool
    public let activeElapsedSeconds: Double
    public let earnedStars: Int
    public let completedAt: Date

    public init(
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

public struct ActiveSessionSnapshotDTO: Equatable, Codable, Sendable {
    public let floorID: Int
    public let seed: UInt64
    public let generatorVersion: Int
    public let isCanonical: Bool
    public let currentStageIndex: Int
    public let workingState: ChallengeWorkingState
    public let submittedAttempts: Int
    public let totalIncorrectSubmissions: Int
    public let highestHintTier: Int
    public let isAssisted: Bool
    public let activeElapsedSeconds: Double
    public let completedStageIndices: Set<Int>
    public let updatedAt: Date

    public init(
        floorID: Int,
        seed: UInt64,
        generatorVersion: Int,
        isCanonical: Bool,
        currentStageIndex: Int,
        workingState: ChallengeWorkingState,
        submittedAttempts: Int,
        totalIncorrectSubmissions: Int,
        highestHintTier: Int,
        isAssisted: Bool,
        activeElapsedSeconds: Double,
        completedStageIndices: Set<Int>,
        updatedAt: Date = Date()
    ) {
        self.floorID = floorID
        self.seed = seed
        self.generatorVersion = generatorVersion
        self.isCanonical = isCanonical
        self.currentStageIndex = currentStageIndex
        self.workingState = workingState
        self.submittedAttempts = submittedAttempts
        self.totalIncorrectSubmissions = totalIncorrectSubmissions
        self.highestHintTier = highestHintTier
        self.isAssisted = isAssisted
        self.activeElapsedSeconds = activeElapsedSeconds
        self.completedStageIndices = completedStageIndices
        self.updatedAt = updatedAt
    }
}

public struct PlayerSettingsDTO: Equatable, Codable, Sendable {
    public var soundEnabled: Bool
    public var hapticsEnabled: Bool
    public var showTimer: Bool
    public var reduceMotionOverride: Bool

    public init(
        soundEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        showTimer: Bool = true,
        reduceMotionOverride: Bool = false
    ) {
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
        self.showTimer = showTimer
        self.reduceMotionOverride = reduceMotionOverride
    }
}

public struct ProgressionState: Equatable, Codable, Sendable {
    public static let totalTowerFloors = 99
    public static let prototypePlayableCap = 10

    public var progressByFloor: [Int: FloorProgressDTO]

    public init(progressByFloor: [Int: FloorProgressDTO] = [:]) {
        if progressByFloor.isEmpty {
            var seeded: [Int: FloorProgressDTO] = [:]
            seeded[1] = FloorProgressDTO(floorID: 1, isUnlocked: true)
            for id in 2...Self.totalTowerFloors {
                seeded[id] = FloorProgressDTO(floorID: id, isUnlocked: false)
            }
            self.progressByFloor = seeded
        } else {
            self.progressByFloor = progressByFloor
        }
    }

    public var currentTargetFloorID: Int {
        for id in 1...Self.prototypePlayableCap {
            let entry = progressByFloor[id]
            if entry?.isUnlocked == true && entry?.isCompleted != true {
                return id
            }
        }
        return Self.prototypePlayableCap
    }

    public var floorsDiscoveredCount: Int {
        (1...Self.prototypePlayableCap).filter { progressByFloor[$0]?.isCompleted == true }.count
    }

    public var totalStars: Int {
        (1...Self.prototypePlayableCap).reduce(0) { $0 + (progressByFloor[$1]?.bestStars ?? 0) }
    }

    public var isWorkshopCompleted: Bool {
        progressByFloor[Self.prototypePlayableCap]?.isCompleted == true
    }

    public func status(for floorID: Int) -> FloorStatus {
        guard floorID >= 1 && floorID <= Self.totalTowerFloors else {
            return .futureUnavailable
        }
        if floorID > Self.prototypePlayableCap {
            return .futureUnavailable
        }
        let record = progressByFloor[floorID]
        if record?.isCompleted == true {
            return .completed(bestStars: record?.bestStars ?? 1)
        }
        if floorID == currentTargetFloorID || record?.isUnlocked == true {
            return .current
        }
        return .locked
    }
}
