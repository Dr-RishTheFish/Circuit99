import Foundation

public enum ChallengeEngineError: Error, Equatable, Sendable {
    case invalidFloorID(Int)
    case floorNotImplemented(Int)
}

public enum ChallengeInteraction: Equatable, Sendable {
    case setResistorValue(componentID: ComponentID, ohms: Double)
    case selectSlot(componentID: ComponentID?)
    case assignSlotOption(componentID: ComponentID, option: SlotPartOption)
    case setNumericalInput(String)
}

public protocol ChallengeEngine: Sendable {
    func floorDescriptors() -> [FloorDescriptor]
    func makeChallenge(
        floorID: Int,
        seed: UInt64?,
        preferCanonical: Bool
    ) throws -> ChallengeInstance
    func apply(
        _ interaction: ChallengeInteraction,
        to state: ChallengeWorkingState,
        in instance: ChallengeInstance
    ) -> ChallengeWorkingState
    func evaluatePreview(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengePreview
    func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> SubmissionOutcome
    func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengeWorkingState
}
