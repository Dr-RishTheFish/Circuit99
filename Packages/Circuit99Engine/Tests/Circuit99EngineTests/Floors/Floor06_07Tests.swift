import XCTest
@testable import Circuit99Engine

final class Floor06_07Tests: XCTestCase {
    private let solver = DCCircuitSolver()
    private let baseEngine = DCChallengeEngine()

    private struct Floor06And07Engine: ChallengeEngine {
        let solver = DCCircuitSolver()
        let base = DCChallengeEngine()

        func floorDescriptors() -> [FloorDescriptor] {
            base.floorDescriptors()
        }

        func makeChallenge(floorID: Int, seed: UInt64?, preferCanonical: Bool) throws -> ChallengeInstance {
            switch floorID {
            case 6:
                return Floor06KCL.makeChallenge(seed: seed, preferCanonical: preferCanonical)
            case 7:
                return Floor07KVL.makeChallenge(seed: seed, preferCanonical: preferCanonical)
            default:
                throw ChallengeEngineError.floorNotImplemented(floorID)
            }
        }

        func apply(_ interaction: ChallengeInteraction, to state: ChallengeWorkingState, in instance: ChallengeInstance) -> ChallengeWorkingState {
            base.apply(interaction, to: state, in: instance)
        }

        func evaluatePreview(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengePreview {
            base.evaluatePreview(for: instance, workingState: workingState, stageIndex: stageIndex)
        }

        func submit(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> SubmissionOutcome {
            switch instance.floorID {
            case 6:
                return Floor06KCL.submit(for: instance, workingState: workingState, solver: solver)
            case 7:
                return Floor07KVL.submit(for: instance, workingState: workingState, solver: solver)
            default:
                return base.submit(for: instance, workingState: workingState, stageIndex: stageIndex)
            }
        }

        func revealSolutionState(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengeWorkingState {
            switch instance.floorID {
            case 6:
                return Floor06KCL.revealSolutionState(for: instance, workingState: workingState)
            case 7:
                return Floor07KVL.revealSolutionState(for: instance, workingState: workingState)
            default:
                return base.revealSolutionState(for: instance, workingState: workingState, stageIndex: stageIndex)
            }
        }
    }

    // MARK: - Presentation & Arrow Helpers

    private func assertPresentationBounds(_ presentation: CircuitPresentation, file: StaticString = #filePath, line: UInt = #line) {
        for (nodeID, pt) in presentation.nodePositions {
            XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y), "Node \(nodeID.rawValue) out of bounds: \(pt)", file: file, line: line)
        }
        for (compID, layout) in presentation.componentLayouts {
            XCTAssertTrue((0.0...1.0).contains(layout.center.x) && (0.0...1.0).contains(layout.center.y), "Component \(compID.rawValue) out of bounds: \(layout.center)", file: file, line: line)
        }
        for segment in presentation.wireSegments {
            for pt in segment.points {
                XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y), "Wire \(segment.id) point out of bounds: \(pt)", file: file, line: line)
            }
        }
        for pt in presentation.junctionPoints {
            XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y), "Junction point out of bounds: \(pt)", file: file, line: line)
        }
        for annotation in presentation.annotations {
            XCTAssertTrue((0.0...1.0).contains(annotation.position.x) && (0.0...1.0).contains(annotation.position.y), "Annotation \(annotation.id) out of bounds: \(annotation.position)", file: file, line: line)
        }
    }

    private func isPositiveFirstAlongAxis(
        component: CircuitComponent,
        orientation: ComponentOrientation,
        nodePositions: [NodeID: SchematicPoint]
    ) -> Bool {
        guard let posPt = nodePositions[component.positiveTerminal],
              let negPt = nodePositions[component.negativeTerminal] else {
            return true
        }
        switch orientation {
        case .horizontal:
            return posPt.x <= negPt.x
        case .vertical:
            return posPt.y <= negPt.y
        }
    }

    /// Verifies that the drawn visual arrow (both `dcCurrentSource` internal arrow and `showCurrentArrow` overlay)
    /// physically points INTO or OUT of `nJ` in agreement with the component terminals and orientation.
    private func verifyKCLVisualArrowGeometry(
        instance: ChallengeInstance,
        solution: CircuitSolution,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let presentation = instance.baseGraph.presentation
        guard let nJPt = presentation.nodePositions[Floor06KCL.junctionNodeID] else {
            return XCTFail("Missing nJ position", file: file, line: line)
        }

        for component in instance.baseGraph.components {
            guard let layout = presentation.componentLayouts[component.id] else { continue }
            XCTAssertTrue(layout.showCurrentArrow, "Expected showCurrentArrow on \(component.id.rawValue)", file: file, line: line)

            let posIsFirst = isPositiveFirstAlongAxis(
                component: component,
                orientation: layout.orientation,
                nodePositions: presentation.nodePositions
            )
            let reverseFlag = layout.currentArrowDirection == .reverse
            let overlayForwardAlongAxis = reverseFlag ? !posIsFirst : posIsFirst

            // Unit direction vector along screen axis (+x right or +y down)
            let overlayDirX: Double = layout.orientation == .horizontal ? (overlayForwardAlongAxis ? 1.0 : -1.0) : 0.0
            let overlayDirY: Double = layout.orientation == .vertical ? (overlayForwardAlongAxis ? 1.0 : -1.0) : 0.0

            // Vector from component center to nJ
            let toJunctionX = nJPt.x - layout.center.x
            let toJunctionY = nJPt.y - layout.center.y
            let dotProduct = overlayDirX * toJunctionX + overlayDirY * toJunctionY

            let arrowPointsIntoJunction = dotProduct > 0.0
            let arrowPointsOutOfJunction = dotProduct < 0.0
            XCTAssertTrue(arrowPointsIntoJunction != arrowPointsOutOfJunction, "Ambiguous spoke geometry for \(component.id.rawValue)", file: file, line: line)

            switch component.kind {
            case .dcCurrentSource(let amperes):
                XCTAssertGreaterThan(amperes, 0.0, "Known KCL source magnitude should be positive", file: file, line: line)
                let sourceInternalForward = posIsFirst ? (amperes >= 0) : !(amperes >= 0)
                XCTAssertEqual(sourceInternalForward, overlayForwardAlongAxis, "Circle arrow and overlay arrow disagree on \(component.id.rawValue)", file: file, line: line)

                if component.negativeTerminal == Floor06KCL.junctionNodeID {
                    XCTAssertTrue(arrowPointsIntoJunction, "Source feeding nJ should draw arrow INTO nJ", file: file, line: line)
                } else {
                    XCTAssertTrue(arrowPointsOutOfJunction, "Source draining nJ should draw arrow OUT of nJ", file: file, line: line)
                    XCTAssertEqual(component.positiveTerminal, Floor06KCL.junctionNodeID, file: file, line: line)
                }

            case .resistor:
                XCTAssertEqual(component.id, Floor06KCL.senseResistorID, file: file, line: line)
                if component.positiveTerminal == Floor06KCL.junctionNodeID && component.negativeTerminal == .ground {
                    if layout.currentArrowDirection == .reverse {
                        XCTAssertTrue(arrowPointsIntoJunction, file: file, line: line)
                    } else {
                        XCTAssertTrue(arrowPointsOutOfJunction, file: file, line: line)
                    }
                } else if component.positiveTerminal == .ground && component.negativeTerminal == Floor06KCL.junctionNodeID {
                    if layout.currentArrowDirection == .reverse {
                        XCTAssertTrue(arrowPointsOutOfJunction, file: file, line: line)
                    } else {
                        XCTAssertTrue(arrowPointsIntoJunction, file: file, line: line)
                    }
                } else {
                    XCTFail("Unexpected R_sense terminals", file: file, line: line)
                }
                XCTAssertNotNil(solution.branchCurrents[component.id], file: file, line: line)

            default:
                break
            }
        }
    }

    // MARK: - Floor 06 Tests

    func testCanonicalFloor06KCLParametersArrowsMNAAndDiagnostics() {
        let instance = Floor06KCL.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 6)
        XCTAssertEqual(instance.mode, .analysis)
        XCTAssertEqual(instance.stages.count, 1)

        let stage = instance.stages[0]
        XCTAssertEqual(stage.primaryButtonTitle, "VERIFY")
        XCTAssertTrue(stage.usesNumericKeypad)
        XCTAssertEqual(stage.keypadUnit, .ampere)
        XCTAssertTrue(stage.keypadAllowsSign)
        XCTAssertEqual(stage.hints.count, 3)

        guard case .numericalAnswer(let spec) = stage.validationPolicy else {
            return XCTFail("Expected numericalAnswer policy on Floor 06")
        }
        XCTAssertEqual(spec.expectedValue, -3.0, accuracy: 1e-9)
        XCTAssertEqual(spec.unit, .ampere)
        XCTAssertEqual(spec.tolerance.absolute, 0.005, accuracy: 1e-9)
        XCTAssertEqual(spec.tolerance.relative, 0.005, accuracy: 1e-9)

        // Presentation bounds & overrides
        assertPresentationBounds(instance.baseGraph.presentation)
        let layouts = instance.baseGraph.presentation.componentLayouts
        XCTAssertEqual(layouts[ComponentID(rawValue: "Is1")]?.displayValueOverride, "I₁ = 5 A")
        XCTAssertEqual(layouts[ComponentID(rawValue: "Is2")]?.displayValueOverride, "I₂ = 8 A")
        XCTAssertEqual(layouts[Floor06KCL.senseResistorID]?.displayValueOverride, "I₃ = ? A")
        XCTAssertEqual(layouts[Floor06KCL.senseResistorID]?.showUnknownBadge, true)
        XCTAssertEqual(layouts[Floor06KCL.senseResistorID]?.hideNominalValue, true)

        // Preview hides live values so answer never leaks
        let preview = baseEngine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertTrue(preview.liveMeasurements.isEmpty)

        // MNA solver check
        guard case .solved(let solution) = solver.solve(instance.baseGraph) else {
            return XCTFail("Expected canonical Floor 06 circuit to solve")
        }
        XCTAssertEqual(solution.nodeVoltages[Floor06KCL.junctionNodeID] ?? .nan, -3.0, accuracy: 1e-9)
        XCTAssertEqual(solution.branchCurrents[Floor06KCL.senseResistorID] ?? .nan, -3.0, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8)

        // Arrow direction convention verification
        verifyKCLVisualArrowGeometry(instance: instance, solution: solution)

        // Incomplete / empty / invalid entries do not count as attempts
        for badInput in ["", "-", ".", "-.", "1.2.3"] {
            let state = baseEngine.apply(.setNumericalInput(badInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor06KCL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertFalse(outcome.isAccepted)
            XCTAssertFalse(outcome.countsAsAttempt)
            XCTAssertEqual(outcome.feedback?.severity, .formatPrompt)
        }

        // Opposite sign (+3) triggers opposite-sign diagnostic without leaking expected value
        let oppositeState = baseEngine.apply(.setNumericalInput("3"), to: ChallengeWorkingState(), in: instance)
        let oppositeOutcome = Floor06KCL.submit(for: instance, workingState: oppositeState, solver: solver)
        XCTAssertFalse(oppositeOutcome.isAccepted)
        XCTAssertTrue(oppositeOutcome.countsAsAttempt)
        XCTAssertTrue(oppositeOutcome.feedback?.message.contains("arrow direction") == true)
        XCTAssertFalse(oppositeOutcome.feedback?.message.contains("-3") == true)

        // Wrong magnitudes (0, 13, -3.02) trigger unbalanced diagnostic without leaking expected value
        for wrongInput in ["0", "13", "-3.02"] {
            let state = baseEngine.apply(.setNumericalInput(wrongInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor06KCL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertFalse(outcome.isAccepted)
            XCTAssertTrue(outcome.countsAsAttempt)
            XCTAssertTrue(outcome.feedback?.message.contains("unbalanced") == true)
            XCTAssertFalse(outcome.feedback?.message.contains("-3") == true)
        }

        // Valid submissions (-3, -3.00, -2.996)
        for validInput in ["-3", "-3.00", "-2.996"] {
            let state = baseEngine.apply(.setNumericalInput(validInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor06KCL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertTrue(outcome.isAccepted)
            XCTAssertTrue(outcome.countsAsAttempt)
            XCTAssertTrue(outcome.completedChallenge)
            XCTAssertEqual(outcome.resolvedSolution?.branchCurrents[Floor06KCL.senseResistorID] ?? .nan, -3.0, accuracy: 1e-9)
        }

        // Reveal solution state + worked solution
        let revealed = Floor06KCL.revealSolutionState(for: instance, workingState: ChallengeWorkingState())
        XCTAssertEqual(revealed.numericalInput, "-3")
        XCTAssertTrue(Floor06KCL.submit(for: instance, workingState: revealed, solver: solver).isAccepted)
        XCTAssertEqual(instance.workedSolution.formula, "∑ I_in = ∑ I_out")
        XCTAssertEqual(instance.workedSolution.substitution, "5 A = 8 A + I₃ ⇒ I₃ = -3 A")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "-3 A")
    }

    func testTwoHundredSeededFloor06ChallengesCoverSignedAndZeroCasesWithMNAParity() {
        var distinctSignatures: Set<String> = []
        var negativeCount = 0
        var positiveCount = 0
        var zeroCount = 0
        var threeBranchCount = 0
        var fourBranchCount = 0

        for seed in UInt64(1)...UInt64(200) {
            let instanceA = Floor06KCL.makeChallenge(seed: seed, preferCanonical: false)
            let instanceB = Floor06KCL.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(instanceA, instanceB)
            XCTAssertFalse(instanceA.isCanonical)
            XCTAssertEqual(instanceA.seed, seed)

            assertPresentationBounds(instanceA.baseGraph.presentation)
            let preview = baseEngine.evaluatePreview(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            XCTAssertTrue(preview.liveMeasurements.isEmpty)

            guard case .numericalAnswer(let spec) = instanceA.stages[0].validationPolicy else {
                return XCTFail("Missing validation spec on seed \(seed)")
            }

            let expected = spec.expectedValue
            XCTAssertTrue((-12.0...12.0).contains(expected), "Expected current out of [-12, 12] on seed \(seed): \(expected)")
            // Clean 0.5 A increments
            XCTAssertEqual((expected * 2.0).rounded(), expected * 2.0, accuracy: 1e-9)

            if expected < -1e-9 {
                negativeCount += 1
            } else if expected > 1e-9 {
                positiveCount += 1
            } else {
                zeroCount += 1
            }

            let currentSources = instanceA.baseGraph.components.filter {
                if case .dcCurrentSource = $0.kind { return true }
                return false
            }
            if currentSources.count == 2 { threeBranchCount += 1 }
            if currentSources.count == 3 { fourBranchCount += 1 }
            XCTAssertTrue(currentSources.count == 2 || currentSources.count == 3)

            for source in currentSources {
                if case .dcCurrentSource(let amps) = source.kind {
                    XCTAssertTrue((0.5...9.0).contains(amps))
                    XCTAssertEqual((amps * 2.0).rounded(), amps * 2.0, accuracy: 1e-9)
                }
            }

            // MNA solve parity
            guard case .solved(let solution) = solver.solve(instanceA.baseGraph) else {
                return XCTFail("Expected solved MNA graph for Floor 06 seed \(seed)")
            }
            XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8)

            let senseLayout = instanceA.baseGraph.presentation.componentLayouts[Floor06KCL.senseResistorID]
            let senseMultiplier = senseLayout?.currentArrowDirection == .reverse ? -1.0 : 1.0
            let solvedMissingCurrent = (solution.branchCurrents[Floor06KCL.senseResistorID] ?? .nan) * senseMultiplier
            XCTAssertEqual(solvedMissingCurrent, expected, accuracy: 1e-9, "MNA branch current mismatch on seed \(seed)")

            verifyKCLVisualArrowGeometry(instance: instanceA, solution: solution)

            let signature = "\(currentSources.count)-\(expected)-\(instanceA.workedSolution.substitution)"
            distinctSignatures.insert(signature)

            // Reveal solution state passes
            let revealed = Floor06KCL.revealSolutionState(for: instanceA, workingState: ChallengeWorkingState())
            XCTAssertTrue(Floor06KCL.submit(for: instanceA, workingState: revealed, solver: solver).isAccepted)

            // Zero target edge checks and non-leaking diagnostics
            if abs(expected) < 1e-9 {
                for zeroToken in ["0", "-0", "0.004"] {
                    let s = baseEngine.apply(.setNumericalInput(zeroToken), to: ChallengeWorkingState(), in: instanceA)
                    XCTAssertTrue(Floor06KCL.submit(for: instanceA, workingState: s, solver: solver).isAccepted)
                }
                let offZero = baseEngine.apply(.setNumericalInput("0.02"), to: ChallengeWorkingState(), in: instanceA)
                let offOutcome = Floor06KCL.submit(for: instanceA, workingState: offZero, solver: solver)
                XCTAssertFalse(offOutcome.isAccepted)
                XCTAssertTrue(offOutcome.feedback?.message.contains("unbalanced") == true)
                XCTAssertFalse(offOutcome.feedback?.message.contains("0") == true)
            } else {
                let flipped = baseEngine.apply(.setNumericalInput(EngineeringFormatter.compact(-expected)), to: ChallengeWorkingState(), in: instanceA)
                let flippedOutcome = Floor06KCL.submit(for: instanceA, workingState: flipped, solver: solver)
                XCTAssertFalse(flippedOutcome.isAccepted)
                XCTAssertTrue(flippedOutcome.feedback?.message.contains("arrow direction") == true)
                XCTAssertFalse(flippedOutcome.feedback?.message.contains(EngineeringFormatter.compact(expected)) == true)
            }
        }

        XCTAssertGreaterThan(distinctSignatures.count, 50)
        XCTAssertGreaterThan(negativeCount, 40)
        XCTAssertGreaterThan(positiveCount, 40)
        XCTAssertGreaterThan(zeroCount, 5)
        XCTAssertGreaterThan(threeBranchCount, 50)
        XCTAssertGreaterThan(fourBranchCount, 50)
    }

    // MARK: - Floor 07 Tests

    func testCanonicalFloor07KVLParametersPolaritiesMNAAndDiagnostics() {
        let instance = Floor07KVL.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 7)
        XCTAssertEqual(instance.mode, .analysis)
        XCTAssertEqual(instance.stages.count, 1)

        let stage = instance.stages[0]
        XCTAssertEqual(stage.primaryButtonTitle, "VERIFY")
        XCTAssertTrue(stage.usesNumericKeypad)
        XCTAssertEqual(stage.keypadUnit, .volt)
        XCTAssertTrue(stage.keypadAllowsSign)
        XCTAssertEqual(stage.hints.count, 3)

        guard case .numericalAnswer(let spec) = stage.validationPolicy else {
            return XCTFail("Expected numericalAnswer policy on Floor 07")
        }
        XCTAssertEqual(spec.expectedValue, 4.0, accuracy: 1e-9)
        XCTAssertEqual(spec.unit, .volt)
        XCTAssertEqual(spec.tolerance.absolute, 0.005, accuracy: 1e-9)
        XCTAssertEqual(spec.tolerance.relative, 0.005, accuracy: 1e-9)

        // Presentation bounds, hidden ohm values, and explicit +/− polarity annotations
        assertPresentationBounds(instance.baseGraph.presentation)
        let layouts = instance.baseGraph.presentation.componentLayouts
        XCTAssertEqual(layouts[Floor07KVL.sourceID]?.displayValueOverride, "V_s = 12 V")
        XCTAssertEqual(layouts[Floor07KVL.resistor1ID]?.displayValueOverride, "V₁ = 5 V")
        XCTAssertEqual(layouts[Floor07KVL.resistor1ID]?.hideNominalValue, true)
        XCTAssertEqual(layouts[Floor07KVL.resistor2ID]?.displayValueOverride, "V₂ = 3 V")
        XCTAssertEqual(layouts[Floor07KVL.resistor2ID]?.hideNominalValue, true)
        XCTAssertEqual(layouts[Floor07KVL.unknownResistorID]?.displayValueOverride, "V_x = ?")
        XCTAssertEqual(layouts[Floor07KVL.unknownResistorID]?.showUnknownBadge, true)
        XCTAssertEqual(layouts[Floor07KVL.unknownResistorID]?.hideNominalValue, true)

        let plusAnnotations = instance.baseGraph.presentation.annotations.filter { $0.style == .polarityPlus }
        let minusAnnotations = instance.baseGraph.presentation.annotations.filter { $0.style == .polarityMinus }
        XCTAssertEqual(plusAnnotations.count, 3)
        XCTAssertEqual(minusAnnotations.count, 3)

        // Live readout hidden
        let preview = baseEngine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertTrue(preview.liveMeasurements.isEmpty)

        // MNA solver check
        guard case .solved(let solution) = solver.solve(instance.baseGraph) else {
            return XCTFail("Expected canonical Floor 07 circuit to solve")
        }
        XCTAssertEqual(solution.branchCurrents[Floor07KVL.resistor1ID] ?? .nan, 1.0, accuracy: 1e-9)
        XCTAssertEqual(solution.componentVoltageDrops[Floor07KVL.resistor1ID] ?? .nan, 5.0, accuracy: 1e-9)
        XCTAssertEqual(solution.componentVoltageDrops[Floor07KVL.resistor2ID] ?? .nan, 3.0, accuracy: 1e-9)
        XCTAssertEqual(solution.componentVoltageDrops[Floor07KVL.unknownResistorID] ?? .nan, 4.0, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8)

        // Empty / incomplete / invalid entries do not penalize
        for badInput in ["", "-", ".", "-."] {
            let state = baseEngine.apply(.setNumericalInput(badInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor07KVL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertFalse(outcome.isAccepted)
            XCTAssertFalse(outcome.countsAsAttempt)
            XCTAssertEqual(outcome.feedback?.severity, .formatPrompt)
        }

        // Opposite sign (-4) triggers polarity diagnostic without leaking expected value
        let oppositeState = baseEngine.apply(.setNumericalInput("-4"), to: ChallengeWorkingState(), in: instance)
        let oppositeOutcome = Floor07KVL.submit(for: instance, workingState: oppositeState, solver: solver)
        XCTAssertFalse(oppositeOutcome.isAccepted)
        XCTAssertTrue(oppositeOutcome.countsAsAttempt)
        XCTAssertTrue(oppositeOutcome.feedback?.message.contains("polarity") == true)
        XCTAssertFalse(oppositeOutcome.feedback?.message.contains("4") == true)

        // Wrong sum (8, 0, 4.05) triggers loop-sum diagnostic without leaking expected value
        for wrongInput in ["8", "0", "4.05"] {
            let state = baseEngine.apply(.setNumericalInput(wrongInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor07KVL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertFalse(outcome.isAccepted)
            XCTAssertTrue(outcome.countsAsAttempt)
            XCTAssertTrue(outcome.feedback?.message.contains("sum to zero") == true)
            XCTAssertFalse(outcome.feedback?.message.contains("4") == true)
        }

        // Valid submissions (4, 4.00, +4)
        for validInput in ["4", "4.00", "+4"] {
            let state = baseEngine.apply(.setNumericalInput(validInput), to: ChallengeWorkingState(), in: instance)
            let outcome = Floor07KVL.submit(for: instance, workingState: state, solver: solver)
            XCTAssertTrue(outcome.isAccepted)
            XCTAssertTrue(outcome.countsAsAttempt)
            XCTAssertTrue(outcome.completedChallenge)
            XCTAssertEqual(outcome.resolvedSolution?.componentVoltageDrops[Floor07KVL.unknownResistorID] ?? .nan, 4.0, accuracy: 1e-9)
        }

        // Reveal solution state + worked solution
        let revealed = Floor07KVL.revealSolutionState(for: instance, workingState: ChallengeWorkingState())
        XCTAssertEqual(revealed.numericalInput, "4")
        XCTAssertTrue(Floor07KVL.submit(for: instance, workingState: revealed, solver: solver).isAccepted)
        XCTAssertEqual(instance.workedSolution.formula, "∑ ΔV = 0")
        XCTAssertEqual(instance.workedSolution.substitution, "+12 V − 5 V − 3 V − V_x = 0 ⇒ V_x = 4 V")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "4 V")
    }

    func testTwoHundredSeededFloor07ChallengesVerifySignedPolaritiesAndMNAParity() {
        var distinctSignatures: Set<String> = []
        var positivePolarityCount = 0
        var flippedNegativePolarityCount = 0
        var oneAmpCount = 0
        var twoAmpCount = 0

        for seed in UInt64(1)...UInt64(200) {
            let instanceA = Floor07KVL.makeChallenge(seed: seed, preferCanonical: false)
            let instanceB = Floor07KVL.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(instanceA, instanceB)
            XCTAssertFalse(instanceA.isCanonical)
            XCTAssertEqual(instanceA.seed, seed)

            assertPresentationBounds(instanceA.baseGraph.presentation)
            let preview = baseEngine.evaluatePreview(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            XCTAssertTrue(preview.liveMeasurements.isEmpty)

            guard case .numericalAnswer(let spec) = instanceA.stages[0].validationPolicy,
                  let vs = instanceA.baseGraph.component(id: Floor07KVL.sourceID),
                  case .dcVoltageSource(let vsVolts) = vs.kind,
                  let r1 = instanceA.baseGraph.component(id: Floor07KVL.resistor1ID),
                  case .resistor(let r1Ohms) = r1.kind,
                  let r2 = instanceA.baseGraph.component(id: Floor07KVL.resistor2ID),
                  case .resistor(let r2Ohms) = r2.kind,
                  let r3 = instanceA.baseGraph.component(id: Floor07KVL.unknownResistorID),
                  case .resistor(let r3Ohms) = r3.kind
            else {
                return XCTFail("Missing Floor 07 structure on seed \(seed)")
            }

            XCTAssertTrue((10.0...36.0).contains(vsVolts))
            XCTAssertGreaterThan(r1Ohms, 0.0)
            XCTAssertGreaterThan(r2Ohms, 0.0)
            XCTAssertGreaterThan(r3Ohms, 0.0)
            XCTAssertNotEqual(spec.expectedValue, 0.0)

            // Hidden ohm values on schematic
            let layouts = instanceA.baseGraph.presentation.componentLayouts
            XCTAssertFalse(layouts[Floor07KVL.resistor1ID]?.displayValueOverride?.contains("Ω") ?? true)
            XCTAssertFalse(layouts[Floor07KVL.resistor2ID]?.displayValueOverride?.contains("Ω") ?? true)
            XCTAssertEqual(layouts[Floor07KVL.unknownResistorID]?.displayValueOverride, "V_x = ?")
            XCTAssertEqual(layouts[Floor07KVL.unknownResistorID]?.showUnknownBadge, true)

            // MNA solver check
            guard case .solved(let solution) = solver.solve(instanceA.baseGraph) else {
                return XCTFail("Expected solved Floor 07 circuit on seed \(seed)")
            }
            XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8)

            let loopI = solution.branchCurrents[Floor07KVL.resistor1ID] ?? .nan
            if abs(loopI - 1.0) < 1e-6 {
                oneAmpCount += 1
            } else if abs(loopI - 2.0) < 1e-6 {
                twoAmpCount += 1
            } else {
                XCTFail("Unexpected loop current \(loopI) on seed \(seed)")
            }

            let solvedVx = solution.componentVoltageDrops[Floor07KVL.unknownResistorID] ?? .nan
            XCTAssertEqual(solvedVx, spec.expectedValue, accuracy: 1e-9)

            // Polarity annotation alignment check
            let rightAnn = instanceA.baseGraph.presentation.annotations.first { $0.id == "pol-vx-right" }
            let leftAnn = instanceA.baseGraph.presentation.annotations.first { $0.id == "pol-vx-left" }
            if spec.expectedValue < 0 {
                flippedNegativePolarityCount += 1
                XCTAssertEqual(r3.positiveTerminal, .ground)
                XCTAssertEqual(r3.negativeTerminal, Floor07KVL.node3ID)
                XCTAssertEqual(rightAnn?.style, .polarityMinus)
                XCTAssertEqual(leftAnn?.style, .polarityPlus)
            } else {
                positivePolarityCount += 1
                XCTAssertEqual(r3.positiveTerminal, Floor07KVL.node3ID)
                XCTAssertEqual(r3.negativeTerminal, .ground)
                XCTAssertEqual(rightAnn?.style, .polarityPlus)
                XCTAssertEqual(leftAnn?.style, .polarityMinus)
            }

            distinctSignatures.insert("\(vsVolts)-\(r1Ohms)-\(r2Ohms)-\(spec.expectedValue)")

            // Reveal solution passes and opposite sign triggers polarity diagnostic without leak
            let revealed = Floor07KVL.revealSolutionState(for: instanceA, workingState: ChallengeWorkingState())
            XCTAssertTrue(Floor07KVL.submit(for: instanceA, workingState: revealed, solver: solver).isAccepted)

            let wrongSign = baseEngine.apply(.setNumericalInput(EngineeringFormatter.compact(-spec.expectedValue)), to: ChallengeWorkingState(), in: instanceA)
            let wrongOutcome = Floor07KVL.submit(for: instanceA, workingState: wrongSign, solver: solver)
            XCTAssertFalse(wrongOutcome.isAccepted)
            XCTAssertTrue(wrongOutcome.feedback?.message.contains("polarity") == true)
            XCTAssertFalse(wrongOutcome.feedback?.message.contains(EngineeringFormatter.compact(abs(spec.expectedValue))) == true)
        }

        XCTAssertGreaterThan(distinctSignatures.count, 50)
        XCTAssertGreaterThan(positivePolarityCount, 90)
        XCTAssertGreaterThan(flippedNegativePolarityCount, 40)
        XCTAssertGreaterThan(oneAmpCount, 60)
        XCTAssertGreaterThan(twoAmpCount, 60)
    }

    func testSessionReducerFlowOnFloors06And07() throws {
        let engine = Floor06And07Engine()
        let reducer = ChallengeSessionReducer(engine: engine)

        // Floor 06: incomplete input never increments attempts, 1 wrong + 1 right -> 2 stars
        let kclInstance = try engine.makeChallenge(floorID: 6, seed: nil, preferCanonical: true)
        var kclSession = ChallengeSessionState(instance: kclInstance)
        kclSession = reducer.reduce(kclSession, action: .interact(.setNumericalInput("-")))
        kclSession = reducer.reduce(kclSession, action: .submit)
        XCTAssertEqual(kclSession.submittedAttempts, 0)
        XCTAssertEqual(kclSession.lastFeedback?.severity, .formatPrompt)

        kclSession = reducer.reduce(kclSession, action: .interact(.setNumericalInput("3")))
        kclSession = reducer.reduce(kclSession, action: .submit)
        XCTAssertEqual(kclSession.submittedAttempts, 1)
        XCTAssertFalse(kclSession.isCompleted)

        kclSession = reducer.reduce(kclSession, action: .interact(.setNumericalInput("-3")))
        kclSession = reducer.reduce(kclSession, action: .submit)
        XCTAssertTrue(kclSession.isCompleted)
        XCTAssertEqual(kclSession.earnedStars, 2)

        // Floor 07: clean first try -> 3 stars; 3 failures -> assisted 1 star
        let kvlInstance = try engine.makeChallenge(floorID: 7, seed: nil, preferCanonical: true)
        var cleanKvl = ChallengeSessionState(instance: kvlInstance)
        cleanKvl = reducer.reduce(cleanKvl, action: .interact(.setNumericalInput("4")))
        cleanKvl = reducer.reduce(cleanKvl, action: .submit)
        XCTAssertTrue(cleanKvl.isCompleted)
        XCTAssertEqual(cleanKvl.earnedStars, 3)

        var assistedKvl = ChallengeSessionState(instance: kvlInstance)
        for _ in 0..<3 {
            assistedKvl = reducer.reduce(assistedKvl, action: .interact(.setNumericalInput("-4")))
            assistedKvl = reducer.reduce(assistedKvl, action: .submit)
        }
        XCTAssertTrue(assistedKvl.shouldOfferAssistedSolution)
        assistedKvl = reducer.reduce(assistedKvl, action: .applyAssistedSolution)
        XCTAssertEqual(assistedKvl.workingState.numericalInput, "4")
        assistedKvl = reducer.reduce(assistedKvl, action: .submit)
        XCTAssertTrue(assistedKvl.isCompleted)
        XCTAssertEqual(assistedKvl.earnedStars, 1)
    }
}
