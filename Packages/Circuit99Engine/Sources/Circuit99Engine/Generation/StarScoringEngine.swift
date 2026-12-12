import Foundation

/// Evaluates 1–3 star completion awards under the strict ordered rubric.
public struct StarScoringEngine: StarScoringProviding, Sendable {
    public init() {}

    public func evaluateStars(for input: StarScoringInput) -> Int {
        if input.isMultiStage {
            // Ordered rubric for Floor 10: 1-star -> 3-star -> 2-star
            if input.totalIncorrectSubmissions >= 3
                || input.highestHintTierRevealed >= 3
                || input.isAssisted {
                return 1
            }
            if input.totalIncorrectSubmissions == 0
                && input.highestHintTierRevealed == 0
                && !input.isAssisted {
                return 3
            }
            return 2
        } else {
            // Ordered rubric for Standard Floors (01-09): 1-star -> 3-star -> 2-star
            if input.submittedAttempts >= 4
                || input.highestHintTierRevealed >= 3
                || input.isAssisted {
                return 1
            }
            if input.submittedAttempts == 1
                && input.highestHintTierRevealed == 0
                && !input.isAssisted {
                return 3
            }
            return 2
        }
    }
}
