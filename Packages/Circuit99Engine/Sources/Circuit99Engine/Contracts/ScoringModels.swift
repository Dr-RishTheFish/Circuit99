import Foundation

public struct StarScoringInput: Equatable, Sendable {
    public let isMultiStage: Bool
    public let submittedAttempts: Int
    public let totalIncorrectSubmissions: Int
    public let highestHintTierRevealed: Int
    public let isAssisted: Bool

    public init(
        isMultiStage: Bool,
        submittedAttempts: Int,
        totalIncorrectSubmissions: Int,
        highestHintTierRevealed: Int,
        isAssisted: Bool
    ) {
        self.isMultiStage = isMultiStage
        self.submittedAttempts = submittedAttempts
        self.totalIncorrectSubmissions = totalIncorrectSubmissions
        self.highestHintTierRevealed = highestHintTierRevealed
        self.isAssisted = isAssisted
    }
}

public protocol StarScoringProviding: Sendable {
    func evaluateStars(for input: StarScoringInput) -> Int
}
