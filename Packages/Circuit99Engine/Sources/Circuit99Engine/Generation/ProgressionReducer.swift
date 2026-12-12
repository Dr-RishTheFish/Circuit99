import Foundation

public enum ProgressionAction: Equatable, Sendable {
    case recordCompletion(floorID: Int, earnedStars: Int, completedAt: Date)
    case resetAll
}

/// Pure progression state reducer managing floors 01...99 unlock and star preservation.
public enum ProgressionReducer {
    public static func reduce(_ state: ProgressionState, action: ProgressionAction) -> ProgressionState {
        switch action {
        case .recordCompletion(let floorID, let earnedStars, let completedAt):
            return recordCompletion(
                in: state,
                floorID: floorID,
                earnedStars: earnedStars,
                completedAt: completedAt
            )
        case .resetAll:
            return ProgressionState()
        }
    }

    public static func recordCompletion(
        in state: ProgressionState,
        floorID: Int,
        earnedStars: Int,
        completedAt: Date = Date()
    ) -> ProgressionState {
        guard floorID >= 1 && floorID <= ProgressionState.prototypePlayableCap else {
            return state
        }

        var next = state
        let clampedStars = min(3, max(1, earnedStars))

        var current = next.progressByFloor[floorID] ?? FloorProgressDTO(floorID: floorID, isUnlocked: true)
        current.isUnlocked = true
        current.isCompleted = true
        current.bestStars = max(current.bestStars, clampedStars)
        current.attemptCount += 1
        current.firstCompletedAt = current.firstCompletedAt ?? completedAt
        current.lastPlayedAt = completedAt
        next.progressByFloor[floorID] = current

        if floorID < ProgressionState.prototypePlayableCap {
            let nextFloorID = floorID + 1
            var unlockedNext = next.progressByFloor[nextFloorID] ?? FloorProgressDTO(floorID: nextFloorID, isUnlocked: true)
            unlockedNext.isUnlocked = true
            next.progressByFloor[nextFloorID] = unlockedNext
        }

        return next
    }
}
