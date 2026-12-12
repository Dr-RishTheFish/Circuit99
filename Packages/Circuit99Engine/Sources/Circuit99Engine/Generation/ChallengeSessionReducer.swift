import Foundation

/// Pure state reducer for active challenge sessions.
public struct ChallengeSessionReducer: Sendable {
    public let engine: any ChallengeEngine
    public let scoringEngine: any StarScoringProviding

    public init(
        engine: any ChallengeEngine = DCChallengeEngine(),
        scoringEngine: any StarScoringProviding = StarScoringEngine()
    ) {
        self.engine = engine
        self.scoringEngine = scoringEngine
    }

    public func reduce(
        _ state: ChallengeSessionState,
        action: ChallengeAction
    ) -> ChallengeSessionState {
        var next = state

        switch action {
        case .interact(let interaction):
            guard !next.isCompleted else { return next }
            next.workingState = engine.apply(interaction, to: next.workingState, in: next.instance)
            next.lastFeedback = nil
            return next

        case .toggleHintDrawer:
            next.isHintDrawerOpen.toggle()
            return next

        case .revealNextHint:
            guard !next.isCompleted else { return next }
            let maxTier = next.currentStage.hints.map(\.tier).max() ?? 3
            if next.highestHintTierRevealed < maxTier {
                next.highestHintTierRevealed += 1
            }
            next.isHintDrawerOpen = true
            return next

        case .submit:
            guard !next.isCompleted else { return next }
            let outcome = engine.submit(
                for: next.instance,
                workingState: next.workingState,
                stageIndex: next.currentStageIndex
            )

            guard outcome.countsAsAttempt else {
                next.lastFeedback = outcome.feedback
                return next
            }

            next.submittedAttempts += 1

            guard outcome.isAccepted else {
                next.totalIncorrectSubmissions += 1
                next.lastFeedback = outcome.feedback
                return next
            }

            next.lastFeedback = nil
            next.completedStageIndices.insert(next.currentStageIndex)

            if outcome.advanceToNextStage && next.currentStageIndex + 1 < next.instance.stages.count {
                next.workingState.lockedComponentIDs.formUnion(next.currentStage.editableComponentIDs)
                next.workingState.selectedSlotID = nil
                next.workingState.numericalInput = ""
                next.currentStageIndex += 1
                next.workingState.lockedComponentIDs.formUnion(next.currentStage.lockedComponentIDs)
                for (componentID, override) in next.currentStage.entryOverrides {
                    next.workingState.componentOverrides[componentID] = override
                }
            } else if outcome.completedChallenge || next.currentStageIndex + 1 >= next.instance.stages.count {
                next.isTimerRunning = false
                let scoringInput = StarScoringInput(
                    isMultiStage: next.instance.mode == .multiStage,
                    submittedAttempts: next.submittedAttempts,
                    totalIncorrectSubmissions: next.totalIncorrectSubmissions,
                    highestHintTierRevealed: next.highestHintTierRevealed,
                    isAssisted: next.isAssisted
                )
                next.earnedStars = scoringEngine.evaluateStars(for: scoringInput)
                next.resolvedWorkedSolution = outcome.customWorkedSolution ?? next.instance.workedSolution
            }
            return next

        case .applyAssistedSolution:
            guard !next.isCompleted else { return next }
            next.isAssisted = true
            next.workingState = engine.revealSolutionState(
                for: next.instance,
                workingState: next.workingState,
                stageIndex: next.currentStageIndex
            )
            next.lastFeedback = nil
            return next

        case .tick(let delta):
            guard !next.isCompleted, next.isTimerRunning, delta.isFinite, delta > 0 else {
                return next
            }
            next.activeElapsedSeconds += delta
            return next

        case .pauseTimer:
            next.isTimerRunning = false
            return next

        case .resumeTimer:
            guard !next.isCompleted else { return next }
            next.isTimerRunning = true
            return next
        }
    }
}
