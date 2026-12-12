import Foundation

public struct ChallengeSessionState: Equatable, Codable, Sendable {
    public let instance: ChallengeInstance
    public var currentStageIndex: Int
    public var workingState: ChallengeWorkingState
    public var submittedAttempts: Int
    public var totalIncorrectSubmissions: Int
    public var highestHintTierRevealed: Int
    public var isHintDrawerOpen: Bool
    public var isAssisted: Bool
    public var activeElapsedSeconds: Double
    public var isTimerRunning: Bool
    public var lastFeedback: DiagnosticFeedback?
    public var completedStageIndices: Set<Int>
    public var earnedStars: Int?
    public var resolvedWorkedSolution: WorkedSolution?

    public init(instance: ChallengeInstance) {
        self.instance = instance
        self.currentStageIndex = 0
        self.workingState = ChallengeWorkingState()
        self.submittedAttempts = 0
        self.totalIncorrectSubmissions = 0
        self.highestHintTierRevealed = 0
        self.isHintDrawerOpen = false
        self.isAssisted = false
        self.activeElapsedSeconds = 0
        self.isTimerRunning = true
        self.lastFeedback = nil
        self.completedStageIndices = []
        self.earnedStars = nil
        self.resolvedWorkedSolution = nil
    }

    public init(snapshot: ActiveSessionSnapshotDTO, instance: ChallengeInstance) {
        self.instance = instance
        self.currentStageIndex = min(max(0, snapshot.currentStageIndex), max(0, instance.stages.count - 1))
        self.workingState = snapshot.workingState
        self.submittedAttempts = snapshot.submittedAttempts
        self.totalIncorrectSubmissions = snapshot.totalIncorrectSubmissions
        self.highestHintTierRevealed = snapshot.highestHintTier
        self.isHintDrawerOpen = false
        self.isAssisted = snapshot.isAssisted
        self.activeElapsedSeconds = snapshot.activeElapsedSeconds
        self.isTimerRunning = true
        self.lastFeedback = nil
        self.completedStageIndices = snapshot.completedStageIndices
        self.earnedStars = nil
        self.resolvedWorkedSolution = nil
    }

    public var currentStage: ChallengeStage {
        let clamped = min(max(0, currentStageIndex), instance.stages.count - 1)
        return instance.stages[clamped]
    }

    public var isCompleted: Bool {
        earnedStars != nil
    }

    public var shouldOfferAssistedSolution: Bool {
        !isCompleted && !isAssisted && totalIncorrectSubmissions >= 3
    }

    public func makeSnapshot(now: Date = Date()) -> ActiveSessionSnapshotDTO {
        ActiveSessionSnapshotDTO(
            floorID: instance.floorID,
            seed: instance.seed,
            generatorVersion: instance.generatorVersion,
            isCanonical: instance.isCanonical,
            currentStageIndex: currentStageIndex,
            workingState: workingState,
            submittedAttempts: submittedAttempts,
            totalIncorrectSubmissions: totalIncorrectSubmissions,
            highestHintTier: highestHintTierRevealed,
            isAssisted: isAssisted,
            activeElapsedSeconds: activeElapsedSeconds,
            completedStageIndices: completedStageIndices,
            updatedAt: now
        )
    }
}

public enum ChallengeAction: Equatable, Sendable {
    case interact(ChallengeInteraction)
    case toggleHintDrawer
    case revealNextHint
    case submit
    case applyAssistedSolution
    case tick(TimeInterval)
    case pauseTimer
    case resumeTimer
}
