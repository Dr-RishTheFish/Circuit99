import XCTest
@testable import Circuit99Engine

final class Floor04_05Tests: XCTestCase {
    private let engine = DCChallengeEngine()
    private let solver = DCCircuitSolver()

    // MARK: - Floor 04: Electrical Power

    func testCanonicalFloor04ParametersDiagnosticsHintsAndSolution() throws {
        let instance = Floor04ElectricalPower.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 4)
        XCTAssertEqual(instance.mode, .tuning)
        XCTAssertEqual(instance.title, "ELECTRICAL POWER")
        XCTAssertEqual(instance.topicTitle, "Electrical Power")
        XCTAssertEqual(instance.stages.count, 1)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "ENERGIZE")
        XCTAssertEqual(instance.stages[0].objectiveText, "Select the load resistor that delivers 24 W.")
        XCTAssertEqual(instance.stages[0].hints.count, 3)

        guard let vs = instance.baseGraph.component(id: Floor04ElectricalPower.sourceID),
              case .dcVoltageSource(let volts) = vs.kind,
              let load = instance.baseGraph.component(id: Floor04ElectricalPower.loadID),
              case .replaceableSlot(let slotSpec) = load.interactionRole
        else {
            return XCTFail("Missing canonical Floor 04 components")
        }

        XCTAssertEqual(volts, 12.0, accuracy: 1e-9)
        XCTAssertEqual(slotSpec.slotLabel, "LOAD RESISTOR")
        let optionOhms: [Double] = slotSpec.availableOptions.compactMap { option in
            if case .resistor(let ohms) = option.kind { return ohms }
            return nil
        }
        XCTAssertEqual(optionOhms, [3.0, 4.0, 6.0, 12.0, 18.0])

        // Initial preview at 12 ohms shows P = 12.0 W
        let initialPreview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.label, "P")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.unit, .watt)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.formattedValue, "12.0")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.numericValue ?? .nan, 12.0, accuracy: 1e-9)

        assertPresentationInBounds(instance.baseGraph.presentation)

        // Initial 12 ohm option -> 12.0 W -> below target diagnostic
        let initialSubmit = Floor04ElectricalPower.submit(
            for: instance,
            workingState: ChallengeWorkingState(),
            solver: solver
        )
        XCTAssertFalse(initialSubmit.isAccepted)
        XCTAssertTrue(initialSubmit.countsAsAttempt)
        XCTAssertTrue(initialSubmit.feedback?.message.contains("12.0 W") == true)
        XCTAssertTrue(initialSubmit.feedback?.message.contains("24 W") == true)
        XCTAssertTrue(initialSubmit.feedback?.message.contains("smaller resistance") == true)

        // Select 4 ohm option -> 36.0 W -> above target diagnostic
        guard let fourOhmOption = slotSpec.availableOptions.first(where: { $0.kind == .resistor(ohms: 4.0) }),
              let eighteenOhmOption = slotSpec.availableOptions.first(where: { $0.kind == .resistor(ohms: 18.0) }),
              let threeOhmOption = slotSpec.availableOptions.first(where: { $0.kind == .resistor(ohms: 3.0) }),
              let sixOhmOption = slotSpec.availableOptions.first(where: { $0.kind == .resistor(ohms: 6.0) })
        else {
            return XCTFail("Missing expected canonical tray options")
        }

        let highPowerState = engine.apply(
            .assignSlotOption(componentID: Floor04ElectricalPower.loadID, option: fourOhmOption),
            to: ChallengeWorkingState(),
            in: instance
        )
        let highPowerOutcome = Floor04ElectricalPower.submit(for: instance, workingState: highPowerState, solver: solver)
        XCTAssertFalse(highPowerOutcome.isAccepted)
        XCTAssertTrue(highPowerOutcome.feedback?.message.contains("36.0 W") == true)
        XCTAssertTrue(highPowerOutcome.feedback?.message.contains("higher resistance") == true)

        // Remaining distractors (3 ohm -> 48.0 W, 18 ohm -> 8.0 W) also rejected
        let threeOhmState = engine.apply(
            .assignSlotOption(componentID: Floor04ElectricalPower.loadID, option: threeOhmOption),
            to: ChallengeWorkingState(),
            in: instance
        )
        XCTAssertFalse(Floor04ElectricalPower.submit(for: instance, workingState: threeOhmState, solver: solver).isAccepted)

        let eighteenOhmState = engine.apply(
            .assignSlotOption(componentID: Floor04ElectricalPower.loadID, option: eighteenOhmOption),
            to: ChallengeWorkingState(),
            in: instance
        )
        XCTAssertFalse(Floor04ElectricalPower.submit(for: instance, workingState: eighteenOhmState, solver: solver).isAccepted)

        // Select 6 ohm option -> 24.0 W, I = 2.00 A -> passes
        let solvedState = engine.apply(
            .assignSlotOption(componentID: Floor04ElectricalPower.loadID, option: sixOhmOption),
            to: ChallengeWorkingState(),
            in: instance
        )
        let solvedPreview = engine.evaluatePreview(for: instance, workingState: solvedState, stageIndex: 0)
        XCTAssertEqual(solvedPreview.liveMeasurements.first?.formattedValue, "24.0")

        let successOutcome = Floor04ElectricalPower.submit(for: instance, workingState: solvedState, solver: solver)
        XCTAssertTrue(successOutcome.isAccepted)
        XCTAssertTrue(successOutcome.completedChallenge)
        XCTAssertEqual(
            successOutcome.resolvedSolution?.componentPowers[Floor04ElectricalPower.loadID] ?? .nan,
            24.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            abs(successOutcome.resolvedSolution?.branchCurrents[Floor04ElectricalPower.loadID] ?? .nan),
            2.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(instance.workedSolution.formula, "P = V² / R")
        XCTAssertEqual(instance.workedSolution.substitution, "R = 12² / 24 = 6 Ω")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "6 Ω")
        XCTAssertTrue(instance.stages[0].hints[1].body.contains("P = V² / R"))
        XCTAssertTrue(instance.stages[0].hints[2].body.contains("12 V"))
        XCTAssertTrue(instance.stages[0].hints[2].body.contains("24 W"))

        // Open-circuit override produces a constructive non-accepted warning rather than crashing
        var openState = ChallengeWorkingState()
        openState.componentOverrides[Floor04ElectricalPower.loadID] = ComponentOverride(
            kind: .resistor(ohms: 6.0),
            faultState: .openCircuit
        )
        let openOutcome = Floor04ElectricalPower.submit(for: instance, workingState: openState, solver: solver)
        XCTAssertFalse(openOutcome.isAccepted)
        XCTAssertTrue(openOutcome.countsAsAttempt)
        XCTAssertNotNil(openOutcome.feedback)

        // Reveal solution state matches 6 ohm and passes
        let revealed = Floor04ElectricalPower.revealSolutionState(for: instance, workingState: ChallengeWorkingState())
        XCTAssertEqual(revealed.componentOverrides[Floor04ElectricalPower.loadID]?.kind, .resistor(ohms: 6.0))
        XCTAssertTrue(Floor04ElectricalPower.submit(for: instance, workingState: revealed, solver: solver).isAccepted)
    }

    func testTwoHundredSeededFloor04ChallengesHaveUniqueTraySolutionAndValidMNA() throws {
        var distinctSignatures: Set<String> = []

        for seed in UInt64(1)...UInt64(200) {
            let instanceA = Floor04ElectricalPower.makeChallenge(seed: seed, preferCanonical: false)
            let instanceB = Floor04ElectricalPower.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(instanceA, instanceB)
            XCTAssertFalse(instanceA.isCanonical)
            XCTAssertEqual(instanceA.seed, seed)

            guard let vs = instanceA.baseGraph.component(id: Floor04ElectricalPower.sourceID),
                  case .dcVoltageSource(let volts) = vs.kind,
                  let load = instanceA.baseGraph.component(id: Floor04ElectricalPower.loadID),
                  case .replaceableSlot(let slotSpec) = load.interactionRole,
                  case .resistor(let initialOhms) = load.kind
            else {
                return XCTFail("Missing Floor 04 components on seed \(seed)")
            }

            XCTAssertTrue((6.0...36.0).contains(volts))
            XCTAssertEqual(volts, volts.rounded(), accuracy: 1e-9)
            XCTAssertEqual(slotSpec.availableOptions.count, 5)

            // Options must be strictly ascending, distinct, and contain initial value
            let optionOhms: [Double] = slotSpec.availableOptions.compactMap { option in
                if case .resistor(let ohms) = option.kind { return ohms }
                return nil
            }
            XCTAssertEqual(optionOhms.count, 5)
            XCTAssertEqual(Set(optionOhms).count, 5)
            XCTAssertEqual(optionOhms, optionOhms.sorted())
            XCTAssertTrue(optionOhms.contains(initialOhms))

            // Initial circuit solves cleanly and fails target
            let initialPreview = engine.evaluatePreview(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            guard case .solved = initialPreview.solveResult else {
                return XCTFail("Expected solved initial Floor 04 circuit on seed \(seed)")
            }
            XCTAssertFalse(
                Floor04ElectricalPower.submit(for: instanceA, workingState: ChallengeWorkingState(), solver: solver).isAccepted,
                "Initial option must not satisfy target on seed \(seed)"
            )

            // Exactly 1 option in the tray passes MNA validation
            var passingOptions: [SlotPartOption] = []
            for option in slotSpec.availableOptions {
                let state = engine.apply(
                    .assignSlotOption(componentID: Floor04ElectricalPower.loadID, option: option),
                    to: ChallengeWorkingState(),
                    in: instanceA
                )
                if Floor04ElectricalPower.submit(for: instanceA, workingState: state, solver: solver).isAccepted {
                    passingOptions.append(option)
                }
            }
            XCTAssertEqual(passingOptions.count, 1, "Expected exactly 1 passing tray option on seed \(seed)")

            // Revealed solution matches the unique passing option
            let revealed = Floor04ElectricalPower.revealSolutionState(for: instanceA, workingState: ChallengeWorkingState())
            XCTAssertEqual(revealed.componentOverrides[Floor04ElectricalPower.loadID]?.kind, passingOptions.first?.kind)
            XCTAssertTrue(Floor04ElectricalPower.submit(for: instanceA, workingState: revealed, solver: solver).isAccepted)

            distinctSignatures.insert("\(volts)-\(optionOhms)-\(initialOhms)-\(instanceA.workedSolution.resultWithUnits)")
        }

        XCTAssertGreaterThan(distinctSignatures.count, 20)
    }

    // MARK: - Floor 05: Voltage Divider

    func testCanonicalFloor05AcceptsAllPhysicallyEquivalentRatiosAndSubstitutesPlayerValues() throws {
        let instance = Floor05VoltageDivider.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 5)
        XCTAssertEqual(instance.mode, .tuning)
        XCTAssertEqual(instance.title, "VOLTAGE DIVIDER")
        XCTAssertEqual(instance.topicTitle, "Voltage Divider")
        XCTAssertEqual(instance.stages.count, 1)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "ENERGIZE")
        XCTAssertEqual(instance.stages[0].objectiveText, "Adjust R₁ and R₂ to produce 4.00 V at V_out.")
        XCTAssertEqual(instance.stages[0].hints.count, 3)

        guard let vs = instance.baseGraph.component(id: Floor05VoltageDivider.sourceID),
              case .dcVoltageSource(let volts) = vs.kind,
              let r1 = instance.baseGraph.component(id: Floor05VoltageDivider.r1ID),
              case .slider(let r1Spec) = r1.interactionRole,
              let r2 = instance.baseGraph.component(id: Floor05VoltageDivider.r2ID),
              case .slider(let r2Spec) = r2.interactionRole
        else {
            return XCTFail("Missing canonical Floor 05 components")
        }

        XCTAssertEqual(volts, 12.0, accuracy: 1e-9)
        XCTAssertEqual(r1Spec.minValue, 2.0, accuracy: 1e-9)
        XCTAssertEqual(r1Spec.maxValue, 24.0, accuracy: 1e-9)
        XCTAssertEqual(r1Spec.step, 2.0, accuracy: 1e-9)
        XCTAssertEqual(r1Spec.initialValue, 6.0, accuracy: 1e-9)
        XCTAssertEqual(r2Spec.minValue, 2.0, accuracy: 1e-9)
        XCTAssertEqual(r2Spec.maxValue, 24.0, accuracy: 1e-9)
        XCTAssertEqual(r2Spec.step, 2.0, accuracy: 1e-9)
        XCTAssertEqual(r2Spec.initialValue, 6.0, accuracy: 1e-9)

        // Initial preview at (6, 6) shows V_out = 6.00 V
        let initialPreview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.label, "V_out")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.unit, .volt)
        XCTAssertEqual(initialPreview.liveMeasurements.first?.formattedValue, "6.00")
        XCTAssertEqual(initialPreview.liveMeasurements.first?.numericValue ?? .nan, 6.0, accuracy: 1e-9)

        assertPresentationInBounds(instance.baseGraph.presentation)

        // All 6 physically equivalent (R1, R2) pairs with R1 = 2 * R2 must pass
        let equivalentPairs: [(Double, Double)] = [
            (4, 2), (8, 4), (12, 6), (16, 8), (20, 10), (24, 12)
        ]
        for (r1Val, r2Val) in equivalentPairs {
            var state = engine.apply(
                .setResistorValue(componentID: Floor05VoltageDivider.r1ID, ohms: r1Val),
                to: ChallengeWorkingState(),
                in: instance
            )
            state = engine.apply(
                .setResistorValue(componentID: Floor05VoltageDivider.r2ID, ohms: r2Val),
                to: state,
                in: instance
            )
            let preview = engine.evaluatePreview(for: instance, workingState: state, stageIndex: 0)
            XCTAssertEqual(preview.liveMeasurements.first?.formattedValue, "4.00")

            let outcome = Floor05VoltageDivider.submit(for: instance, workingState: state, solver: solver)
            XCTAssertTrue(outcome.isAccepted, "Equivalent pair (\(r1Val), \(r2Val)) must be accepted")
            XCTAssertTrue(outcome.completedChallenge)
            XCTAssertEqual(
                outcome.resolvedSolution?.nodeVoltages[Floor05VoltageDivider.outNodeID] ?? .nan,
                4.0,
                accuracy: 1e-9
            )

            let expectedSub = "\(Int(volts)) · \(Int(r2Val)) / (\(Int(r1Val)) + \(Int(r2Val))) = 4.00 V"
            XCTAssertEqual(outcome.customWorkedSolution?.formula, "V_out = V_in · R₂ / (R₁ + R₂)")
            XCTAssertEqual(outcome.customWorkedSolution?.substitution, expectedSub)
        }

        // Wrong ratio above target: (10, 6) -> 4.50 V -> directional diagnostic
        var highVState = engine.apply(
            .setResistorValue(componentID: Floor05VoltageDivider.r1ID, ohms: 10),
            to: ChallengeWorkingState(),
            in: instance
        )
        highVState = engine.apply(
            .setResistorValue(componentID: Floor05VoltageDivider.r2ID, ohms: 6),
            to: highVState,
            in: instance
        )
        let highVOutcome = Floor05VoltageDivider.submit(for: instance, workingState: highVState, solver: solver)
        XCTAssertFalse(highVOutcome.isAccepted)
        XCTAssertTrue(highVOutcome.countsAsAttempt)
        XCTAssertTrue(highVOutcome.feedback?.message.contains("4.50 V") == true)
        XCTAssertTrue(highVOutcome.feedback?.message.contains("above 4.00 V") == true)
        XCTAssertTrue(highVOutcome.feedback?.message.contains("Decrease R₂ or increase R₁") == true)

        // Wrong ratio below target: (12, 4) -> 3.00 V -> directional diagnostic
        var lowVState = engine.apply(
            .setResistorValue(componentID: Floor05VoltageDivider.r1ID, ohms: 12),
            to: ChallengeWorkingState(),
            in: instance
        )
        lowVState = engine.apply(
            .setResistorValue(componentID: Floor05VoltageDivider.r2ID, ohms: 4),
            to: lowVState,
            in: instance
        )
        let lowVOutcome = Floor05VoltageDivider.submit(for: instance, workingState: lowVState, solver: solver)
        XCTAssertFalse(lowVOutcome.isAccepted)
        XCTAssertTrue(lowVOutcome.feedback?.message.contains("3.00 V") == true)
        XCTAssertTrue(lowVOutcome.feedback?.message.contains("below 4.00 V") == true)
        XCTAssertTrue(lowVOutcome.feedback?.message.contains("Increase R₂ or decrease R₁") == true)

        // Canonical worked solution & progressive hints check
        XCTAssertEqual(instance.workedSolution.formula, "V_out = V_in · R₂ / (R₁ + R₂)")
        XCTAssertEqual(instance.workedSolution.substitution, "12 · 4 / (8 + 4) = 4.00 V")
        XCTAssertEqual(instance.workedSolution.resultWithUnits, "4.00 V")
        XCTAssertTrue(instance.stages[0].hints[1].body.contains("V_out = V_in"))
        XCTAssertTrue(instance.stages[0].hints[2].body.contains("1 / 3"))

        // Open-circuit override produces a constructive non-accepted warning rather than crashing
        var openState = ChallengeWorkingState()
        openState.componentOverrides[Floor05VoltageDivider.r2ID] = ComponentOverride(
            kind: .resistor(ohms: 6.0),
            faultState: .openCircuit
        )
        let openOutcome = Floor05VoltageDivider.submit(for: instance, workingState: openState, solver: solver)
        XCTAssertFalse(openOutcome.isAccepted)
        XCTAssertTrue(openOutcome.countsAsAttempt)
        XCTAssertNotNil(openOutcome.feedback)

        // Reveal solution state lands on slider ticks and passes
        let revealed = Floor05VoltageDivider.revealSolutionState(for: instance, workingState: ChallengeWorkingState())
        XCTAssertTrue(Floor05VoltageDivider.submit(for: instance, workingState: revealed, solver: solver).isAccepted)
    }

    func testTwoHundredSeededFloor05ChallengesHaveAtLeastThreeReachableValidPairs() throws {
        var distinctSignatures: Set<String> = []
        let ticks = stride(from: 2.0, through: 24.0, by: 2.0).map { $0 }

        for seed in UInt64(1)...UInt64(200) {
            let instanceA = Floor05VoltageDivider.makeChallenge(seed: seed, preferCanonical: false)
            let instanceB = Floor05VoltageDivider.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(instanceA, instanceB)
            XCTAssertFalse(instanceA.isCanonical)
            XCTAssertEqual(instanceA.seed, seed)

            guard let vs = instanceA.baseGraph.component(id: Floor05VoltageDivider.sourceID),
                  case .dcVoltageSource(let volts) = vs.kind,
                  let r1 = instanceA.baseGraph.component(id: Floor05VoltageDivider.r1ID),
                  case .slider(let r1Spec) = r1.interactionRole,
                  let r2 = instanceA.baseGraph.component(id: Floor05VoltageDivider.r2ID),
                  case .slider(let r2Spec) = r2.interactionRole,
                  case .physicalCondition(let phys) = instanceA.stages[0].validationPolicy,
                  let firstCondition = phys.conditions.first,
                  case .nodeVoltage(_, let targetVolts, _) = firstCondition
            else {
                return XCTFail("Missing Floor 05 components on seed \(seed)")
            }

            XCTAssertTrue((6.0...30.0).contains(volts))
            XCTAssertEqual(volts, volts.rounded(), accuracy: 1e-9)
            XCTAssertEqual(targetVolts, targetVolts.rounded(), accuracy: 1e-9)
            XCTAssertEqual(r1Spec.minValue, 2.0)
            XCTAssertEqual(r1Spec.maxValue, 24.0)
            XCTAssertEqual(r1Spec.step, 2.0)
            XCTAssertEqual(r2Spec.minValue, 2.0)
            XCTAssertEqual(r2Spec.maxValue, 24.0)
            XCTAssertEqual(r2Spec.step, 2.0)

            // Initial pair must solve cleanly and be off-target
            let initialPreview = engine.evaluatePreview(for: instanceA, workingState: ChallengeWorkingState(), stageIndex: 0)
            guard case .solved = initialPreview.solveResult else {
                return XCTFail("Expected solved initial Floor 05 circuit on seed \(seed)")
            }
            XCTAssertFalse(
                Floor05VoltageDivider.submit(for: instanceA, workingState: ChallengeWorkingState(), solver: solver).isAccepted,
                "Initial pair must be off-target on seed \(seed)"
            )

            // Verify at least 3 reachable valid (R1, R2) pairs on step 2 ohm within [2, 24]
            var validPairCount = 0
            for r1Val in ticks {
                for r2Val in ticks {
                    let expectedV = volts * r2Val / (r1Val + r2Val)
                    if abs(expectedV - targetVolts) <= 0.02 {
                        var state = engine.apply(
                            .setResistorValue(componentID: Floor05VoltageDivider.r1ID, ohms: r1Val),
                            to: ChallengeWorkingState(),
                            in: instanceA
                        )
                        state = engine.apply(
                            .setResistorValue(componentID: Floor05VoltageDivider.r2ID, ohms: r2Val),
                            to: state,
                            in: instanceA
                        )
                        let outcome = Floor05VoltageDivider.submit(for: instanceA, workingState: state, solver: solver)
                        XCTAssertTrue(outcome.isAccepted, "Equivalent pair (\(r1Val), \(r2Val)) failed MNA submit on seed \(seed)")
                        validPairCount += 1
                    }
                }
            }
            XCTAssertGreaterThanOrEqual(validPairCount, 3, "Expected >= 3 reachable pairs on seed \(seed)")

            // Revealed solution passes MNA submit and sits on slider ticks
            let revealed = Floor05VoltageDivider.revealSolutionState(for: instanceA, workingState: ChallengeWorkingState())
            guard case .resistor(let r1Sol)? = revealed.componentOverrides[Floor05VoltageDivider.r1ID]?.kind,
                  case .resistor(let r2Sol)? = revealed.componentOverrides[Floor05VoltageDivider.r2ID]?.kind
            else {
                return XCTFail("Expected revealed overrides on seed \(seed)")
            }
            XCTAssertTrue(ticks.contains(r1Sol))
            XCTAssertTrue(ticks.contains(r2Sol))
            XCTAssertTrue(Floor05VoltageDivider.submit(for: instanceA, workingState: revealed, solver: solver).isAccepted)

            distinctSignatures.insert("\(volts)-\(targetVolts)-\(r1Spec.initialValue)-\(r2Spec.initialValue)")
        }

        XCTAssertGreaterThan(distinctSignatures.count, 15)
    }

    // MARK: - Helpers

    private func assertPresentationInBounds(
        _ presentation: CircuitPresentation,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        for (nodeID, pt) in presentation.nodePositions {
            XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y), "Node \(nodeID.rawValue) out of bounds", file: file, line: line)
        }
        for (compID, layout) in presentation.componentLayouts {
            XCTAssertTrue((0.0...1.0).contains(layout.center.x) && (0.0...1.0).contains(layout.center.y), "Component \(compID.rawValue) out of bounds", file: file, line: line)
        }
        for segment in presentation.wireSegments {
            for pt in segment.points {
                XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y), "Wire \(segment.id) out of bounds", file: file, line: line)
            }
        }
    }
}
