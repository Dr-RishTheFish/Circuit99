import XCTest
@testable import Circuit99Engine

final class ScoringAndProgressionTests: XCTestCase {
    private let scorer = StarScoringEngine()

    func testStandardFloorStarScoringExhaustiveMatrix() {
        for attempts in 1...5 {
            for hintTier in 0...3 {
                for isAssisted in [false, true] {
                    let stars = scorer.evaluateStars(
                        for: StarScoringInput(
                            isMultiStage: false,
                            submittedAttempts: attempts,
                            totalIncorrectSubmissions: max(0, attempts - 1),
                            highestHintTierRevealed: hintTier,
                            isAssisted: isAssisted
                        )
                    )

                    let expected: Int
                    if attempts >= 4 || hintTier >= 3 || isAssisted {
                        expected = 1
                    } else if attempts == 1 && hintTier == 0 && !isAssisted {
                        expected = 3
                    } else {
                        expected = 2
                    }
                    XCTAssertEqual(
                        stars,
                        expected,
                        "Mismatch for attempts=\(attempts), hintTier=\(hintTier), assisted=\(isAssisted)"
                    )
                }
            }
        }
    }

    func testMultiStageFloor10StarScoringExhaustiveMatrix() {
        for incorrect in 0...4 {
            for hintTier in 0...3 {
                for isAssisted in [false, true] {
                    let stars = scorer.evaluateStars(
                        for: StarScoringInput(
                            isMultiStage: true,
                            submittedAttempts: incorrect + 3,
                            totalIncorrectSubmissions: incorrect,
                            highestHintTierRevealed: hintTier,
                            isAssisted: isAssisted
                        )
                    )

                    let expected: Int
                    if incorrect >= 3 || hintTier >= 3 || isAssisted {
                        expected = 1
                    } else if incorrect == 0 && hintTier == 0 && !isAssisted {
                        expected = 3
                    } else {
                        expected = 2
                    }
                    XCTAssertEqual(
                        stars,
                        expected,
                        "Mismatch for incorrect=\(incorrect), hintTier=\(hintTier), assisted=\(isAssisted)"
                    )
                }
            }
        }
    }

    func testProgressionSequentialUnlockBestStarsPreservationAndCap() {
        var state = ProgressionState()
        XCTAssertEqual(state.floorsDiscoveredCount, 0)
        XCTAssertEqual(state.totalStars, 0)
        XCTAssertEqual(state.currentTargetFloorID, 1)
        XCTAssertEqual(state.status(for: 1), .current)
        XCTAssertEqual(state.status(for: 2), .locked)
        XCTAssertEqual(state.status(for: 11), .futureUnavailable)
        XCTAssertFalse(state.isWorkshopCompleted)

        let t1 = Date(timeIntervalSince1970: 1000)
        state = ProgressionReducer.recordCompletion(in: state, floorID: 1, earnedStars: 3, completedAt: t1)
        XCTAssertEqual(state.floorsDiscoveredCount, 1)
        XCTAssertEqual(state.totalStars, 3)
        XCTAssertEqual(state.currentTargetFloorID, 2)
        XCTAssertEqual(state.status(for: 1), .completed(bestStars: 3))
        XCTAssertEqual(state.status(for: 2), .current)
        XCTAssertEqual(state.status(for: 3), .locked)
        XCTAssertEqual(state.progressByFloor[1]?.firstCompletedAt, t1)
        XCTAssertEqual(state.progressByFloor[1]?.attemptCount, 1)

        // Replay Floor 01 with 1 star -> preserves 3 stars and firstCompletedAt
        let t2 = Date(timeIntervalSince1970: 2000)
        state = ProgressionReducer.recordCompletion(in: state, floorID: 1, earnedStars: 1, completedAt: t2)
        XCTAssertEqual(state.status(for: 1), .completed(bestStars: 3))
        XCTAssertEqual(state.progressByFloor[1]?.bestStars, 3)
        XCTAssertEqual(state.progressByFloor[1]?.attemptCount, 2)
        XCTAssertEqual(state.progressByFloor[1]?.firstCompletedAt, t1)
        XCTAssertEqual(state.progressByFloor[1]?.lastPlayedAt, t2)

        // Complete Floors 2...10 sequentially
        for floor in 2...10 {
            state = ProgressionReducer.recordCompletion(in: state, floorID: floor, earnedStars: 2, completedAt: t2)
        }
        XCTAssertEqual(state.floorsDiscoveredCount, 10)
        XCTAssertEqual(state.totalStars, 3 + 9 * 2)
        XCTAssertTrue(state.isWorkshopCompleted)
        XCTAssertEqual(state.status(for: 10), .completed(bestStars: 2))
        XCTAssertEqual(state.status(for: 11), .futureUnavailable)
        XCTAssertEqual(state.progressByFloor[11]?.isUnlocked, false)

        // Reset restores initial state
        state = ProgressionReducer.reduce(state, action: .resetAll)
        XCTAssertEqual(state.floorsDiscoveredCount, 0)
        XCTAssertEqual(state.status(for: 1), .current)
        XCTAssertEqual(state.status(for: 2), .locked)
    }
}
