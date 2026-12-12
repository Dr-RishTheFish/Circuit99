import XCTest
@testable import Circuit99Engine

final class Floor02_03_08Tests: XCTestCase {
    private let solver = DCCircuitSolver()
    private let engine = DCChallengeEngine()

    // MARK: - Floor 02: Series Circuits

    func testFloor02CanonicalDiagnosticsParityAndSolution() {
        let instance = Floor02SeriesCircuits.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 2)
        XCTAssertEqual(instance.mode, .analysis)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "VERIFY")
        XCTAssertTrue(instance.stages[0].usesNumericKeypad)
        XCTAssertEqual(instance.stages[0].keypadUnit, .ohm)
        XCTAssertFalse(instance.stages[0].keypadAllowsSign)

        // Live preview must not expose hidden probes
        let preview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertTrue(preview.liveMeasurements.isEmpty)

        // EquivalentResistanceAnalyzer parity
        let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
            in: instance.baseGraph,
            between: Floor02SeriesCircuits.node1ID,
            and: .ground
        )
        guard case .value(let reqOhms) = reqResult else {
            return XCTFail("Expected finite R_eq for Floor 02 canonical")
        }
        XCTAssertEqual(reqOhms, 12.0, accuracy: 1e-9)

        // Empty / incomplete numeric entries do not count as attempt
        let emptyOutcome = Floor02SeriesCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: ""),
            solver: solver
        )
        XCTAssertFalse(emptyOutcome.isAccepted)
        XCTAssertFalse(emptyOutcome.countsAsAttempt)
        XCTAssertEqual(emptyOutcome.feedback?.severity, .formatPrompt)

        // Wrong parallel calculation 2.67 triggers parallel diagnostic and hides answer
        let parallelOutcome = Floor02SeriesCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "2.67"),
            solver: solver
        )
        XCTAssertFalse(parallelOutcome.isAccepted)
        XCTAssertTrue(parallelOutcome.countsAsAttempt)
        XCTAssertTrue(parallelOutcome.feedback?.message.contains("parallel") == true)
        XCTAssertFalse(parallelOutcome.feedback?.message.contains("12") == true)

        // Non-positive input diagnostic
        let zeroOutcome = Floor02SeriesCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "0"),
            solver: solver
        )
        XCTAssertFalse(zeroOutcome.isAccepted)
        XCTAssertTrue(zeroOutcome.countsAsAttempt)
        XCTAssertTrue(zeroOutcome.feedback?.message.contains("greater than zero") == true)

        // Small (< max) input diagnostic
        let smallOutcome = Floor02SeriesCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "6"),
            solver: solver
        )
        XCTAssertFalse(smallOutcome.isAccepted)
        XCTAssertTrue(smallOutcome.feedback?.message.contains("smaller") == true)

        // Correct input 12 passes
        let passOutcome = Floor02SeriesCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "12"),
            solver: solver
        )
        XCTAssertTrue(passOutcome.isAccepted)
        XCTAssertTrue(passOutcome.completedChallenge)
        XCTAssertEqual(passOutcome.resolvedSolution?.deliveredCurrents[Floor02SeriesCircuits.sourceID] ?? .nan, 1.0, accuracy: 1e-9)
        XCTAssertEqual(instance.workedSolution.formula, "R_eq = R₁ + R₂")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "12 Ω")
    }

    func testFloor02TwoHundredSeedsParityAndNoAnswerLeak() {
        var distinctAnswers: Set<String> = []

        for seed in UInt64(1)...UInt64(200) {
            let a = Floor02SeriesCircuits.makeChallenge(seed: seed, preferCanonical: false)
            let b = Floor02SeriesCircuits.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(a, b)
            XCTAssertFalse(a.isCanonical)

            guard case .numericalAnswer(let spec) = a.stages[0].validationPolicy else {
                return XCTFail("Missing numerical spec on Floor 02 seed \(seed)")
            }

            let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
                in: a.baseGraph,
                between: Floor02SeriesCircuits.node1ID,
                and: .ground
            )
            guard case .value(let analyzerReq) = reqResult else {
                return XCTFail("Analyzer failed on Floor 02 seed \(seed)")
            }
            XCTAssertEqual(spec.expectedValue, analyzerReq, accuracy: 1e-9)

            // MNA solve parity
            guard case .solved(let sol) = solver.solve(a.baseGraph),
                  case .dcVoltageSource(let vs)? = a.baseGraph.component(id: Floor02SeriesCircuits.sourceID)?.kind
            else {
                return XCTFail("Solver failed on Floor 02 seed \(seed)")
            }
            XCTAssertEqual(sol.deliveredCurrents[Floor02SeriesCircuits.sourceID] ?? .nan, vs / analyzerReq, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(sol.powerBalanceResidual, 1e-8)

            // Reveal solution submits cleanly
            let revealed = Floor02SeriesCircuits.revealSolutionState(for: a, workingState: ChallengeWorkingState())
            let submitPass = Floor02SeriesCircuits.submit(for: a, workingState: revealed, solver: solver)
            XCTAssertTrue(submitPass.isAccepted)

            // Wrong answer diagnostic never leaks expected value
            let wrongOutcome = Floor02SeriesCircuits.submit(
                for: a,
                workingState: ChallengeWorkingState(numericalInput: "999"),
                solver: solver
            )
            XCTAssertFalse(wrongOutcome.isAccepted)
            let expectedStr = EngineeringFormatter.compact(spec.expectedValue)
            XCTAssertFalse(wrongOutcome.feedback?.message.contains(expectedStr) == true)

            distinctAnswers.insert(expectedStr)
        }

        XCTAssertGreaterThan(distinctAnswers.count, 15)
    }

    // MARK: - Floor 03: Parallel Circuits

    func testFloor03CanonicalDiagnosticsParityAndSolution() {
        let instance = Floor03ParallelCircuits.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 3)
        XCTAssertEqual(instance.mode, .analysis)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "VERIFY")

        let preview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertTrue(preview.liveMeasurements.isEmpty)

        let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
            in: instance.baseGraph,
            between: Floor03ParallelCircuits.topNodeID,
            and: .ground
        )
        guard case .value(let reqOhms) = reqResult else {
            return XCTFail("Expected finite R_eq for Floor 03 canonical")
        }
        XCTAssertEqual(reqOhms, 2.0, accuracy: 1e-9)

        // Series sum mistake (9) triggers series diagnostic without revealing 2
        let seriesMistake = Floor03ParallelCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "9"),
            solver: solver
        )
        XCTAssertFalse(seriesMistake.isAccepted)
        XCTAssertTrue(seriesMistake.feedback?.message.contains("series sum") == true)
        XCTAssertFalse(seriesMistake.feedback?.message.contains("2") == true)

        // >= smallest branch (3) triggers < min branch diagnostic without revealing 2
        let minMistake = Floor03ParallelCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "3"),
            solver: solver
        )
        XCTAssertFalse(minMistake.isAccepted)
        XCTAssertTrue(minMistake.feedback?.message.contains("strictly less than") == true)
        XCTAssertFalse(minMistake.feedback?.message.contains("2") == true)

        // Correct value 2 passes
        let passOutcome = Floor03ParallelCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "2"),
            solver: solver
        )
        XCTAssertTrue(passOutcome.isAccepted)
        XCTAssertEqual(passOutcome.resolvedSolution?.deliveredCurrents[Floor03ParallelCircuits.sourceID] ?? .nan, 6.0, accuracy: 1e-9)
        XCTAssertEqual(instance.workedSolution.formula, "1/R_eq = 1/R₁ + 1/R₂")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "2 Ω")
    }

    func testFloor03TwoHundredSeedsParityAndIntegerExactness() {
        var distinctAnswers: Set<String> = []

        for seed in UInt64(1)...UInt64(200) {
            let a = Floor03ParallelCircuits.makeChallenge(seed: seed, preferCanonical: false)
            let b = Floor03ParallelCircuits.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(a, b)
            XCTAssertFalse(a.isCanonical)

            guard case .numericalAnswer(let spec) = a.stages[0].validationPolicy else {
                return XCTFail("Missing numerical spec on Floor 03 seed \(seed)")
            }

            XCTAssertEqual(spec.expectedValue, spec.expectedValue.rounded(), accuracy: 1e-9)

            let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
                in: a.baseGraph,
                between: Floor03ParallelCircuits.topNodeID,
                and: .ground
            )
            guard case .value(let analyzerReq) = reqResult else {
                return XCTFail("Analyzer failed on Floor 03 seed \(seed)")
            }
            XCTAssertEqual(spec.expectedValue, analyzerReq, accuracy: 1e-9)

            guard case .solved(let sol) = solver.solve(a.baseGraph),
                  case .dcVoltageSource(let vs)? = a.baseGraph.component(id: Floor03ParallelCircuits.sourceID)?.kind
            else {
                return XCTFail("Solver failed on Floor 03 seed \(seed)")
            }
            XCTAssertEqual(sol.deliveredCurrents[Floor03ParallelCircuits.sourceID] ?? .nan, vs / analyzerReq, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(sol.powerBalanceResidual, 1e-8)

            let revealed = Floor03ParallelCircuits.revealSolutionState(for: a, workingState: ChallengeWorkingState())
            XCTAssertTrue(Floor03ParallelCircuits.submit(for: a, workingState: revealed, solver: solver).isAccepted)

            let expectedStr = EngineeringFormatter.compact(spec.expectedValue)
            let wrongOutcome = Floor03ParallelCircuits.submit(
                for: a,
                workingState: ChallengeWorkingState(numericalInput: "0.5"),
                solver: solver
            )
            XCTAssertFalse(wrongOutcome.isAccepted)
            XCTAssertFalse(wrongOutcome.feedback?.message.contains(expectedStr) == true)

            distinctAnswers.insert(expectedStr)
        }

        XCTAssertGreaterThan(distinctAnswers.count, 5)
    }

    // MARK: - Floor 08: Mixed Circuits

    func testFloor08CanonicalDiagnosticsParityAndDetailedSteps() {
        let instance = Floor08MixedCircuits.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 8)
        XCTAssertEqual(instance.mode, .analysis)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "VERIFY")

        let preview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertTrue(preview.liveMeasurements.isEmpty)

        let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
            in: instance.baseGraph,
            between: Floor08MixedCircuits.nInID,
            and: .ground
        )
        guard case .value(let reqOhms) = reqResult else {
            return XCTFail("Expected finite R_eq for Floor 08 canonical")
        }
        XCTAssertEqual(reqOhms, 6.0, accuracy: 1e-9)

        // All-series mistake 13 (4 + 6 + 3) triggers series mistake diagnostic without leaking 6
        let allSeriesMistake = Floor08MixedCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "13"),
            solver: solver
        )
        XCTAssertFalse(allSeriesMistake.isAccepted)
        XCTAssertTrue(allSeriesMistake.feedback?.message.contains("parallel branch first") == true)
        XCTAssertFalse(allSeriesMistake.feedback?.message.contains("6") == true)

        // General mismatch
        let wrongOutcome = Floor08MixedCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "10"),
            solver: solver
        )
        XCTAssertFalse(wrongOutcome.isAccepted)
        XCTAssertFalse(wrongOutcome.feedback?.message.contains("6") == true)

        // Correct value 6 passes
        let passOutcome = Floor08MixedCircuits.submit(
            for: instance,
            workingState: ChallengeWorkingState(numericalInput: "6"),
            solver: solver
        )
        XCTAssertTrue(passOutcome.isAccepted)
        XCTAssertEqual(passOutcome.resolvedSolution?.deliveredCurrents[Floor08MixedCircuits.sourceID] ?? .nan, 3.0, accuracy: 1e-9)
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "6 Ω")
        XCTAssertEqual(instance.workedSolution.detailedSteps.count, 3)
    }

    func testFloor08TwoHundredSeedsCoverBothPatternsAndMatchEquivalentResistanceAnalyzer() {
        var sawPatternA = false
        var sawPatternB = false
        var distinctAnswers: Set<String> = []

        for seed in UInt64(1)...UInt64(200) {
            let a = Floor08MixedCircuits.makeChallenge(seed: seed, preferCanonical: false)
            let b = Floor08MixedCircuits.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(a, b)
            XCTAssertFalse(a.isCanonical)

            if a.workedSolution.formula.contains("R₁ + (R₂ ∥ R₃)") {
                sawPatternA = true
            } else if a.workedSolution.formula.contains("(R₁ + R₂) ∥ R₃") {
                sawPatternB = true
            }

            guard case .numericalAnswer(let spec) = a.stages[0].validationPolicy else {
                return XCTFail("Missing numerical spec on Floor 08 seed \(seed)")
            }
            XCTAssertEqual(spec.expectedValue, spec.expectedValue.rounded(), accuracy: 1e-9)

            let reqResult = EquivalentResistanceAnalyzer.loadEquivalentResistance(
                in: a.baseGraph,
                between: Floor08MixedCircuits.nInID,
                and: .ground
            )
            guard case .value(let analyzerReq) = reqResult else {
                return XCTFail("Analyzer failed on Floor 08 seed \(seed)")
            }
            XCTAssertEqual(spec.expectedValue, analyzerReq, accuracy: 1e-9)

            guard case .solved(let sol) = solver.solve(a.baseGraph),
                  case .dcVoltageSource(let vs)? = a.baseGraph.component(id: Floor08MixedCircuits.sourceID)?.kind
            else {
                return XCTFail("Solver failed on Floor 08 seed \(seed)")
            }
            XCTAssertEqual(sol.deliveredCurrents[Floor08MixedCircuits.sourceID] ?? .nan, vs / analyzerReq, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(sol.powerBalanceResidual, 1e-8)

            // Presentation bounds check
            for (_, pt) in a.baseGraph.presentation.nodePositions {
                XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y))
            }
            for (_, layout) in a.baseGraph.presentation.componentLayouts {
                XCTAssertTrue((0.0...1.0).contains(layout.center.x) && (0.0...1.0).contains(layout.center.y))
            }

            let revealed = Floor08MixedCircuits.revealSolutionState(for: a, workingState: ChallengeWorkingState())
            XCTAssertTrue(Floor08MixedCircuits.submit(for: a, workingState: revealed, solver: solver).isAccepted)

            let expectedStr = EngineeringFormatter.compact(spec.expectedValue)
            let wrongOutcome = Floor08MixedCircuits.submit(
                for: a,
                workingState: ChallengeWorkingState(numericalInput: "0.25"),
                solver: solver
            )
            XCTAssertFalse(wrongOutcome.isAccepted)
            XCTAssertFalse(wrongOutcome.feedback?.message.contains(expectedStr) == true)

            distinctAnswers.insert(expectedStr)
        }

        XCTAssertTrue(sawPatternA, "Expected Pattern A in 200 seeded runs")
        XCTAssertTrue(sawPatternB, "Expected Pattern B in 200 seeded runs")
        XCTAssertGreaterThan(distinctAnswers.count, 8)
    }
}
