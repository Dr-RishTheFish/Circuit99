import XCTest
@testable import Circuit99Engine

final class Floor01Tests: XCTestCase {
    private let engine = DCChallengeEngine()

    func testFloorRoutingErrorsForUnimplementedAndInvalidFloors() {
        XCTAssertEqual(engine.floorDescriptors().count, 99)
        XCTAssertEqual(engine.floorDescriptors().first?.isAvailableInCurrentBuild, true)

        for floorID in 2...10 {
            XCTAssertThrowsError(try engine.makeChallenge(floorID: floorID, seed: nil, preferCanonical: true)) { error in
                XCTAssertEqual(error as? ChallengeEngineError, .floorNotImplemented(floorID))
            }
        }

        for invalidID in [-1, 0, 11, 42, 99, 100] {
            XCTAssertThrowsError(try engine.makeChallenge(floorID: invalidID, seed: nil, preferCanonical: true)) { error in
                XCTAssertEqual(error as? ChallengeEngineError, .invalidFloorID(invalidID))
            }
        }
    }

    func testCanonicalFloor01ParametersDiagnosticsHintsAndSolution() throws {
        let instance = try engine.makeChallenge(floorID: 1, seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 1)
        XCTAssertEqual(instance.mode, .tuning)
        XCTAssertEqual(instance.stages.count, 1)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "RESTORE POWER")
        XCTAssertEqual(instance.stages[0].hints.count, 3)
        XCTAssertEqual(instance.baseGraph.component(id: Floor01OhmsLaw.sourceID)?.label, "Vs")

        // Initial preview at 12 ohms shows 1.00 A
        let initialPreview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.formattedValue, "1.00")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.numericValue ?? .nan, 1.0, accuracy: 1e-9)

        // Presentation bounds check
        for (_, pt) in instance.baseGraph.presentation.nodePositions {
            XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y))
        }
        for (_, layout) in instance.baseGraph.presentation.componentLayouts {
            XCTAssertTrue((0.0...1.0).contains(layout.center.x) && (0.0...1.0).contains(layout.center.y))
        }

        // 3 ohms -> 4.00 A -> directional diagnostic to increase resistance
        let lowRState = engine.apply(
            .setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: 3.0),
            to: ChallengeWorkingState(),
            in: instance
        )
        let lowROutcome = engine.submit(for: instance, workingState: lowRState, stageIndex: 0)
        XCTAssertFalse(lowROutcome.isAccepted)
        XCTAssertTrue(lowROutcome.countsAsAttempt)
        XCTAssertTrue(lowROutcome.feedback?.message.contains("4.00 A") == true)
        XCTAssertTrue(lowROutcome.feedback?.message.contains("Increase the resistance") == true)

        // 5 ohms -> 2.40 A -> directional diagnostic to lower resistance
        let highRState = engine.apply(
            .setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: 5.0),
            to: ChallengeWorkingState(),
            in: instance
        )
        let highROutcome = engine.submit(for: instance, workingState: highRState, stageIndex: 0)
        XCTAssertFalse(highROutcome.isAccepted)
        XCTAssertTrue(highROutcome.feedback?.message.contains("2.40 A") == true)
        XCTAssertTrue(highROutcome.feedback?.message.contains("Lower the resistance") == true)

        // 4 ohms -> 3.00 A -> passes
        let solvedState = engine.apply(
            .setResistorValue(componentID: Floor01OhmsLaw.resistorID, ohms: 4.0),
            to: ChallengeWorkingState(),
            in: instance
        )
        let successOutcome = engine.submit(for: instance, workingState: solvedState, stageIndex: 0)
        XCTAssertTrue(successOutcome.isAccepted)
        XCTAssertTrue(successOutcome.completedChallenge)
        XCTAssertEqual(successOutcome.resolvedSolution?.branchCurrents[Floor01OhmsLaw.resistorID] ?? .nan, 3.0, accuracy: 1e-9)
        XCTAssertEqual(instance.workedSolution.formula, "V = IR")
        XCTAssertEqual(instance.workedSolution.substitution, "R = 12 V / 3 A = 4 Ω")
    }

    func testTwoHundredSeededFloor01ChallengesAreDeterministicAndReachable() throws {
        var distinctSignatures: Set<String> = []

        for seed in UInt64(1)...UInt64(200) {
            let instanceA = try engine.makeChallenge(floorID: 1, seed: seed, preferCanonical: false)
            let instanceB = try engine.makeChallenge(floorID: 1, seed: seed, preferCanonical: false)
            XCTAssertEqual(instanceA, instanceB)
            XCTAssertFalse(instanceA.isCanonical)
            XCTAssertEqual(instanceA.seed, seed)

            guard let r1 = instanceA.baseGraph.component(id: Floor01OhmsLaw.resistorID),
                  case .slider(let sliderSpec) = r1.interactionRole,
                  let vs = instanceA.baseGraph.component(id: Floor01OhmsLaw.sourceID),
                  case .dcVoltageSource(let volts) = vs.kind
            else {
                return XCTFail("Missing Floor 01 components for seed \(seed)")
            }

            XCTAssertEqual(sliderSpec.step, 1.0)
            XCTAssertTrue((6.0...48.0).contains(volts))
            distinctSignatures.insert("\(volts)-\(instanceA.workedSolution.resultWithUnits)-\(sliderSpec.initialValue)")

            // Initial state solves cleanly and fails target
            let initialPreview = engine.evaluatePreview(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            guard case .solved = initialPreview.solveResult else {
                return XCTFail("Expected solved initial circuit for seed \(seed)")
            }
            let initialSubmit = engine.submit(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            XCTAssertFalse(initialSubmit.isAccepted, "Initial value should not already satisfy target on seed \(seed)")

            // Revealed solution lies strictly on slider tick and passes MNA validation
            let solutionState = engine.revealSolutionState(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            guard let override = solutionState.componentOverrides[Floor01OhmsLaw.resistorID],
                  case .resistor(let rSol) = override.kind
            else {
                return XCTFail("Expected revealed resistor override on seed \(seed)")
            }
            XCTAssertTrue((sliderSpec.minValue...sliderSpec.maxValue).contains(rSol))
            XCTAssertEqual(rSol, rSol.rounded(), accuracy: 1e-9)

            let solvedSubmit = engine.submit(for: instanceA, workingState: solutionState, stageIndex: 0)
            XCTAssertTrue(solvedSubmit.isAccepted, "Revealed solution must pass MNA validation on seed \(seed)")
        }

        XCTAssertGreaterThan(distinctSignatures.count, 20)
    }
}
