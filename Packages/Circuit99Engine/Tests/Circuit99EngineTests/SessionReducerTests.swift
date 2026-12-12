import XCTest
@testable import Circuit99Engine

final class SessionReducerTests: XCTestCase {
    private let engine = DCChallengeEngine()

    func testInitialFloor01PreviewShowsOneAmpAtTwelveOhmsAndSliderMovesNeverPenalize() throws {
        let instance = try engine.makeChallenge(floorID: 1, seed: nil, preferCanonical: true)
        var session = ChallengeSessionState(instance: instance)
        let reducer = ChallengeSessionReducer(engine: engine)

        let initialPreview = engine.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 0)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.formattedValue, "1.00")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.unit, .ampere)

        // Sweep slider repeatedly & toggle hint drawer without revealing hints
        for r in [18.0, 6.0, 24.0, 8.0, 4.0] {
            session = reducer.reduce(session, action: .interact(.setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: r)))
        }
        session = reducer.reduce(session, action: .toggleHintDrawer)
        session = reducer.reduce(session, action: .toggleHintDrawer)
        XCTAssertEqual(session.submittedAttempts, 0)
        XCTAssertEqual(session.totalIncorrectSubmissions, 0)
        XCTAssertEqual(session.highestHintTierRevealed, 0)

        let targetPreview = engine.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 0)
        XCTAssertEqual(targetPreview.liveMeasurements.first?.formattedValue, "3.00")

        session = reducer.reduce(session, action: .submit)
        XCTAssertTrue(session.isCompleted)
        XCTAssertEqual(session.submittedAttempts, 1)
        XCTAssertEqual(session.earnedStars, 3)
        XCTAssertFalse(session.isTimerRunning)
        XCTAssertNotNil(session.resolvedWorkedSolution)
    }

    func testRepeatedFailedAttemptsTriggerAssistedOfferAndOneStarCap() throws {
        let instance = try engine.makeChallenge(floorID: 1, seed: nil, preferCanonical: true)
        var session = ChallengeSessionState(instance: instance)
        let reducer = ChallengeSessionReducer(engine: engine)

        // Fail 3 times at 12 ohms
        for _ in 0..<3 {
            session = reducer.reduce(session, action: .submit)
            XCTAssertNotNil(session.lastFeedback)
            XCTAssertFalse(session.isCompleted)
        }
        XCTAssertEqual(session.submittedAttempts, 3)
        XCTAssertEqual(session.totalIncorrectSubmissions, 3)
        XCTAssertTrue(session.shouldOfferAssistedSolution)

        session = reducer.reduce(session, action: .applyAssistedSolution)
        XCTAssertTrue(session.isAssisted)
        XCTAssertFalse(session.shouldOfferAssistedSolution)
        XCTAssertNil(session.lastFeedback)

        let assistedPreview = engine.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 0)
        XCTAssertEqual(assistedPreview.liveMeasurements.first?.formattedValue, "3.00")

        session = reducer.reduce(session, action: .submit)
        XCTAssertTrue(session.isCompleted)
        XCTAssertEqual(session.earnedStars, 1)
    }

    func testHintsTimerAndSnapshotRoundTripFidelity() throws {
        let instance = try engine.makeChallenge(floorID: 1, seed: nil, preferCanonical: true)
        var session = ChallengeSessionState(instance: instance)
        let reducer = ChallengeSessionReducer(engine: engine)

        session = reducer.reduce(session, action: .tick(12.5))
        session = reducer.reduce(session, action: .pauseTimer)
        session = reducer.reduce(session, action: .tick(30.0)) // ignored while paused
        session = reducer.reduce(session, action: .resumeTimer)
        session = reducer.reduce(session, action: .tick(11.5))
        XCTAssertEqual(session.activeElapsedSeconds, 24.0, accuracy: 1e-9)

        // Reveal hints up to Tier 2, then close/reopen drawer (does not advance to Tier 3)
        session = reducer.reduce(session, action: .revealNextHint)
        XCTAssertEqual(session.highestHintTierRevealed, 1)
        XCTAssertTrue(session.isHintDrawerOpen)
        session = reducer.reduce(session, action: .toggleHintDrawer)
        XCTAssertFalse(session.isHintDrawerOpen)
        session = reducer.reduce(session, action: .toggleHintDrawer)
        XCTAssertTrue(session.isHintDrawerOpen)
        XCTAssertEqual(session.highestHintTierRevealed, 1)

        session = reducer.reduce(session, action: .interact(.setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: 6.0)))
        session = reducer.reduce(session, action: .submit) // wrong: 1 attempt
        XCTAssertEqual(session.submittedAttempts, 1)

        // Snapshot Codable round-trip
        let snapshot = session.makeSnapshot()
        let encoded = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(ActiveSessionSnapshotDTO.self, from: encoded)
        let restored = ChallengeSessionState(snapshot: decoded, instance: instance)

        XCTAssertEqual(restored.workingState, session.workingState)
        XCTAssertEqual(restored.submittedAttempts, 1)
        XCTAssertEqual(restored.highestHintTierRevealed, 1)
        XCTAssertEqual(restored.activeElapsedSeconds, 24.0, accuracy: 1e-9)

        // Complete from restored session at 4 ohms -> 2 stars (2 attempts, hint tier 1)
        var next = reducer.reduce(restored, action: .interact(.setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: 4.0)))
        next = reducer.reduce(next, action: .submit)
        XCTAssertEqual(next.earnedStars, 2)
    }

    func testNonCountingNumericPromptAndMultiStageLockingViaStubEngine() {
        let compA = ComponentID(rawValue: "A")
        let compB = ComponentID(rawValue: "B")

        struct MultiStageStubEngine: ChallengeEngine {
            let compA: ComponentID
            let compB: ComponentID

            func floorDescriptors() -> [FloorDescriptor] { [] }
            func makeChallenge(floorID: Int, seed: UInt64?, preferCanonical: Bool) throws -> ChallengeInstance {
                let g = CircuitGraph(
                    id: "stub",
                    nodes: [CircuitNode(id: .ground)],
                    components: [],
                    presentation: CircuitPresentation(nodePositions: [:], wireSegments: [], componentLayouts: [:])
                )
                let numSpec = NumericalValidationSpec(
                    expectedValue: 5.0,
                    unit: .ampere,
                    tolerance: ToleranceSpec(absolute: 0.01, relative: 0.01)
                )
                let stage0 = ChallengeStage(
                    stageIndex: 0,
                    title: "S1",
                    objectiveText: "S1",
                    primaryButtonTitle: "ENERGIZE",
                    editableComponentIDs: [compA],
                    validationPolicy: .numericalAnswer(numSpec),
                    hints: [HintTier(tier: 1, title: "H1", body: "B1")]
                )
                let stage1 = ChallengeStage(
                    stageIndex: 1,
                    title: "S2",
                    objectiveText: "S2",
                    primaryButtonTitle: "VERIFY",
                    editableComponentIDs: [compB],
                    usesNumericKeypad: true,
                    keypadUnit: .ampere,
                    validationPolicy: .numericalAnswer(numSpec),
                    hints: [HintTier(tier: 1, title: "H1", body: "B1")]
                )
                return ChallengeInstance(
                    floorID: 10,
                    generatorVersion: 1,
                    seed: 1,
                    isCanonical: true,
                    difficultyClassification: "Boss",
                    title: "WORKSHOP",
                    topicTitle: "Workshop",
                    mode: .multiStage,
                    baseGraph: g,
                    stages: [stage0, stage1],
                    workedSolution: WorkedSolution(formula: "F", substitution: "S", resultWithUnits: "5 A", meaning: "M")
                )
            }

            func apply(_ interaction: ChallengeInteraction, to state: ChallengeWorkingState, in instance: ChallengeInstance) -> ChallengeWorkingState {
                var next = state
                if case .setNumericalInput(let value) = interaction {
                    next.numericalInput = value
                }
                return next
            }

            func evaluatePreview(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengePreview {
                ChallengePreview(effectiveGraph: instance.baseGraph, solveResult: .invalid(.missingGroundNode), liveMeasurements: [])
            }

            func submit(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> SubmissionOutcome {
                if workingState.numericalInput.isEmpty {
                    return SubmissionOutcome(
                        isAccepted: false,
                        countsAsAttempt: false,
                        feedback: DiagnosticFeedback(message: "Enter value", severity: .formatPrompt, countsAsAttempt: false)
                    )
                }
                if stageIndex == 0 {
                    return SubmissionOutcome(isAccepted: true, countsAsAttempt: true, advanceToNextStage: true)
                }
                return SubmissionOutcome(isAccepted: true, countsAsAttempt: true, completedChallenge: true)
            }

            func revealSolutionState(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengeWorkingState {
                workingState
            }
        }

        let stub = MultiStageStubEngine(compA: compA, compB: compB)
        let instance = try! stub.makeChallenge(floorID: 10, seed: 1, preferCanonical: true)
        var session = ChallengeSessionState(instance: instance)
        let reducer = ChallengeSessionReducer(engine: stub)

        // Empty submit does NOT increment attempts
        session = reducer.reduce(session, action: .submit)
        XCTAssertEqual(session.submittedAttempts, 0)
        XCTAssertEqual(session.totalIncorrectSubmissions, 0)
        XCTAssertEqual(session.lastFeedback?.severity, .formatPrompt)

        // Valid stage 0 submit locks compA, clears input, advances stage
        session = reducer.reduce(session, action: .interact(.setNumericalInput("5")))
        session = reducer.reduce(session, action: .submit)
        XCTAssertEqual(session.currentStageIndex, 1)
        XCTAssertEqual(session.completedStageIndices, [0])
        XCTAssertTrue(session.workingState.lockedComponentIDs.contains(compA))
        XCTAssertEqual(session.workingState.numericalInput, "")

        // Valid stage 1 submit completes multi-stage challenge with 3 stars
        session = reducer.reduce(session, action: .interact(.setNumericalInput("5")))
        session = reducer.reduce(session, action: .submit)
        XCTAssertTrue(session.isCompleted)
        XCTAssertEqual(session.earnedStars, 3)
    }
}
