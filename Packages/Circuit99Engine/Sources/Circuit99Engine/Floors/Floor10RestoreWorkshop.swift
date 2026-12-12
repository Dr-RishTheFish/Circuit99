import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 10: Restore the Workshop (3-Stage Boss).
public enum Floor10RestoreWorkshop {
    public static let floorID = 10
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 10001
    public static let defaultSeededReplaySeed: UInt64 = 10101

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let swLightID = ComponentID(rawValue: "SW_light")
    public static let ballastID = ComponentID(rawValue: "R_ballast")
    public static let lampID = ComponentID(rawValue: "R_lamp")

    public static let swCtrlID = ComponentID(rawValue: "SW_ctrl")
    public static let rCtrl1ID = ComponentID(rawValue: "R_ctrl1")
    public static let rCtrl2ID = ComponentID(rawValue: "R_ctrl2")

    public static let busNodeID = NodeID(rawValue: "nBus")
    public static let litANodeID = NodeID(rawValue: "nLitA")
    public static let lightNodeID = NodeID(rawValue: "nLight")
    public static let ctrlANodeID = NodeID(rawValue: "nCtrlA")
    public static let ctrlOutNodeID = NodeID(rawValue: "nCtrlOut")

    public static let lampCurrentProbeID = "I_lamp"
    public static let ctrlVoltageProbeID = "V_ctrl"
    public static let totalCurrentProbeID = "I_total"
    public static let eqResistanceProbeID = "R_eq"

    private enum Stage1FaultKind: CaseIterable, Sendable {
        case openBallast
        case openSwitchLight
        case wrongBallast
    }

    private enum Stage3QueryKind: Sendable {
        case totalCurrent
        case equivalentResistance
    }

    private struct CandidateParameters: Sendable {
        let m: Int
        let c: Int
        let ballastSol: Int
        let rLamp: Int
        let rB1: Int
        let rCtrl1Sol: Int
        let rCtrl2: Int
        let rB2: Int
        let vsVolts: Int
        let stage1TargetCurrent: Int
        let stage2TargetVoltage: Int
        let stage3ExpectedCurrent: Int
        let stage3ExpectedReq: Int
    }

    private static let candidatePool: [CandidateParameters] = {
        var pool: [CandidateParameters] = []
        for m in [3, 4] {
            for c in [2, 3, 4, 5] {
                let rB1 = m * c
                let ballastSol = c
                let rLamp = (m - 1) * c
                let rB2 = m * c * (m - 1)
                let rCtrl2 = rB1
                let rCtrl1Sol = rB2 - rCtrl2
                let vsVolts = rB2
                pool.append(
                    CandidateParameters(
                        m: m,
                        c: c,
                        ballastSol: ballastSol,
                        rLamp: rLamp,
                        rB1: rB1,
                        rCtrl1Sol: rCtrl1Sol,
                        rCtrl2: rCtrl2,
                        rB2: rB2,
                        vsVolts: vsVolts,
                        stage1TargetCurrent: m - 1,
                        stage2TargetVoltage: rB1,
                        stage3ExpectedCurrent: m,
                        stage3ExpectedReq: c * (m - 1)
                    )
                )
            }
        }
        return pool
    }()

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            let canonicalParams = CandidateParameters(
                m: 4,
                c: 2,
                ballastSol: 2,
                rLamp: 6,
                rB1: 8,
                rCtrl1Sol: 16,
                rCtrl2: 8,
                rB2: 24,
                vsVolts: 24,
                stage1TargetCurrent: 3,
                stage2TargetVoltage: 8,
                stage3ExpectedCurrent: 4,
                stage3ExpectedReq: 6
            )
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                parameters: canonicalParams,
                faultKind: .openBallast,
                queryKind: .totalCurrent
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let params = rng.pick(from: candidatePool) ?? CandidateParameters(
            m: 4,
            c: 2,
            ballastSol: 2,
            rLamp: 6,
            rB1: 8,
            rCtrl1Sol: 16,
            rCtrl2: 8,
            rB2: 24,
            vsVolts: 24,
            stage1TargetCurrent: 3,
            stage2TargetVoltage: 8,
            stage3ExpectedCurrent: 4,
            stage3ExpectedReq: 6
        )

        let faults = Stage1FaultKind.allCases
        let faultKind = faults[Int((effectiveSeed &- 1) % UInt64(faults.count))]
        let queryKind: Stage3QueryKind = rng.nextIndex(upperBound: 2) == 0 ? .totalCurrent : .equivalentResistance

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Boss",
            parameters: params,
            faultKind: faultKind,
            queryKind: queryKind
        )
    }

    public static func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        let clampedStage = min(max(0, stageIndex), max(0, instance.stages.count - 1))
        guard instance.stages.indices.contains(clampedStage) else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Invalid Floor 10 stage index.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let stage = instance.stages[clampedStage]
        let effectiveGraph = instance.baseGraph.applying(overrides: workingState.componentOverrides)

        switch clampedStage {
        case 0:
            return submitStage1(
                stage: stage,
                effectiveGraph: effectiveGraph,
                solver: solver
            )
        case 1:
            return submitStage2(
                stage: stage,
                effectiveGraph: effectiveGraph,
                solver: solver
            )
        default:
            return submitStage3(
                instance: instance,
                stage: stage,
                effectiveGraph: effectiveGraph,
                workingState: workingState,
                solver: solver
            )
        }
    }

    public static func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengeWorkingState {
        var next = workingState
        let clampedStage = min(max(0, stageIndex), max(0, instance.stages.count - 1))

        switch clampedStage {
        case 0:
            guard let vsComp = instance.baseGraph.component(id: sourceID),
                  case .dcVoltageSource(let vsVolts) = vsComp.kind,
                  let lampComp = instance.baseGraph.component(id: lampID),
                  case .resistor(let rLamp) = lampComp.kind,
                  case .physicalCondition(let spec) = instance.stages[0].validationPolicy,
                  let targetI = extractCurrentTarget(from: spec, componentID: lampID),
                  targetI > 0
            else {
                return next
            }
            let rBallastTarget = max(1.0, (vsVolts / targetI) - rLamp)
            next.componentOverrides[swLightID] = ComponentOverride(kind: .idealSwitch(isClosed: true), faultState: .nominal)
            next.componentOverrides[ballastID] = ComponentOverride(kind: .resistor(ohms: rBallastTarget.rounded()), faultState: .nominal)
            return next

        case 1:
            guard let vsComp = instance.baseGraph.component(id: sourceID),
                  case .dcVoltageSource(let vsVolts) = vsComp.kind,
                  let rCtrl2Comp = instance.baseGraph.component(id: rCtrl2ID),
                  case .resistor(let rCtrl2) = rCtrl2Comp.kind,
                  case .physicalCondition(let spec) = instance.stages[1].validationPolicy,
                  let targetV = extractVoltageTarget(from: spec, nodeID: ctrlOutNodeID),
                  targetV > 0
            else {
                return next
            }
            var rCtrl1Target = rCtrl2 * (vsVolts - targetV) / targetV
            if let rCtrl1Comp = instance.baseGraph.component(id: rCtrl1ID),
               case .slider(let sliderSpec) = rCtrl1Comp.interactionRole {
                rCtrl1Target = DCChallengeEngine.snapSliderValue(rCtrl1Target, spec: sliderSpec)
            }
            next.componentOverrides[swCtrlID] = ComponentOverride(kind: .idealSwitch(isClosed: true), faultState: .nominal)
            next.componentOverrides[rCtrl1ID] = ComponentOverride(kind: .resistor(ohms: rCtrl1Target), faultState: .nominal)
            return next

        default:
            guard case .numericalAnswer(let spec) = instance.stages[2].validationPolicy else {
                return next
            }
            let effectiveGraph = instance.baseGraph.applying(overrides: next.componentOverrides)
            let expected: Double
            if spec.unit == .ampere, case .solved(let sol) = DCCircuitSolver().solve(effectiveGraph) {
                expected = abs(sol.deliveredCurrents[sourceID] ?? spec.expectedValue)
            } else if spec.unit == .ohm,
                      case .value(let req) = EquivalentResistanceAnalyzer.loadEquivalentResistance(
                          in: effectiveGraph,
                          between: busNodeID,
                          and: .ground
                      ) {
                expected = req
            } else {
                expected = spec.expectedValue
            }
            next.numericalInput = EngineeringFormatter.compact(expected, maxPrecision: 2)
            return next
        }
    }

    // MARK: - Stage Submit Helpers

    private static func submitStage1(
        stage: ChallengeStage,
        effectiveGraph: CircuitGraph,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        guard case .physicalCondition(let spec) = stage.validationPolicy,
              let targetCurrent = extractCurrentTarget(from: spec, componentID: lampID)
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Stage 1 lighting specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let targetFixed = EngineeringFormatter.fixed(targetCurrent, precision: 2)

        switch solver.solve(effectiveGraph) {
        case .openCircuit(let diag):
            let vLitA = diag.partialNodeVoltages[litANodeID] ?? 0.0
            let message: String
            if !diag.energizedComponents.contains(swLightID) || abs(vLitA) <= 0.05 {
                message = "Lighting switch SW_light is open — close SW_light to feed the ballast."
            } else {
                message = "Lighting branch voltage stops at the ballast — replace the open ballast resistor."
            }
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(message: message, severity: .warning, countsAsAttempt: true)
            )

        case .invalid:
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(
                    message: "Lighting branch has an invalid short; keep a resistive ballast in series with the lamp.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )

        case .solved(let solution):
            if DCChallengeEngine.validatePhysicalSpec(spec, solution: solution) {
                return SubmissionOutcome(
                    isAccepted: true,
                    countsAsAttempt: true,
                    feedback: nil,
                    advanceToNextStage: true,
                    completedChallenge: false,
                    resolvedSolution: solution
                )
            }

            let iLamp = abs(solution.branchCurrents[lampID] ?? 0.0)
            let iFixed = EngineeringFormatter.fixed(iLamp, precision: 2)
            let message: String
            if !solution.conductingComponents.contains(swLightID) {
                message = "Lighting switch SW_light is open — close SW_light to energize the lamp."
            } else if iLamp < targetCurrent {
                message = "Lamp current is \(iFixed) A (below \(targetFixed) A). Choose a smaller ballast resistance."
            } else {
                message = "Lamp current is \(iFixed) A (above \(targetFixed) A). Choose a larger ballast resistance."
            }

            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(message: message, severity: .warning, countsAsAttempt: true)
            )
        }
    }

    private static func submitStage2(
        stage: ChallengeStage,
        effectiveGraph: CircuitGraph,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        guard case .physicalCondition(let spec) = stage.validationPolicy,
              let targetVoltage = extractVoltageTarget(from: spec, nodeID: ctrlOutNodeID)
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Stage 2 control specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        switch solver.solve(effectiveGraph) {
        case .solved(let solution):
            if DCChallengeEngine.validatePhysicalSpec(spec, solution: solution) {
                return SubmissionOutcome(
                    isAccepted: true,
                    countsAsAttempt: true,
                    feedback: nil,
                    advanceToNextStage: true,
                    completedChallenge: false,
                    resolvedSolution: solution
                )
            }

            let vCtrl = solution.nodeVoltages[ctrlOutNodeID] ?? 0.0
            let vCtrlFixed = EngineeringFormatter.fixed(vCtrl, precision: 2)
            let targetFixed = EngineeringFormatter.fixed(targetVoltage, precision: 2)
            let message: String
            if vCtrl < targetVoltage {
                message = "V_ctrl reads \(vCtrlFixed) V (below \(targetFixed) V). Lower R_ctrl1 so more voltage reaches V_ctrl."
            } else {
                message = "V_ctrl reads \(vCtrlFixed) V (above \(targetFixed) V). Increase R_ctrl1 to divide V_ctrl down."
            }
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(message: message, severity: .warning, countsAsAttempt: true)
            )

        case .openCircuit, .invalid:
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(
                    message: "Control branch is not energized; verify control switch and divider resistors.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }
    }

    private static func submitStage3(
        instance: ChallengeInstance,
        stage: ChallengeStage,
        effectiveGraph: CircuitGraph,
        workingState: ChallengeWorkingState,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        guard case .numericalAnswer(let spec) = stage.validationPolicy else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Stage 3 verification specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let parsedValue: Double
        switch DCChallengeEngine.validateNumericalInput(workingState.numericalInput, spec: spec) {
        case .parsed(let value):
            parsedValue = value
        case .feedback(let promptFeedback):
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: promptFeedback
            )
        }

        guard case .solved(let solution) = solver.solve(effectiveGraph) else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(
                    message: "Both workshop branches must be energized before final verification.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }

        let isResistanceQuery = spec.unit == .ohm
        let expectedValue: Double
        if isResistanceQuery {
            guard case .value(let reqOhms) = EquivalentResistanceAnalyzer.loadEquivalentResistance(
                in: effectiveGraph,
                between: busNodeID,
                and: .ground
            ) else {
                return SubmissionOutcome(
                    isAccepted: false,
                    countsAsAttempt: true,
                    feedback: DiagnosticFeedback(
                        message: "Unable to measure equivalent workshop resistance across the bus.",
                        severity: .warning,
                        countsAsAttempt: true
                    )
                )
            }
            expectedValue = reqOhms
        } else {
            expectedValue = abs(solution.deliveredCurrents[sourceID] ?? spec.expectedValue)
        }

        let liveSpec = NumericalValidationSpec(
            expectedValue: expectedValue,
            unit: spec.unit,
            displayPrecision: spec.displayPrecision,
            roundingPolicy: spec.roundingPolicy,
            tolerance: spec.tolerance
        )

        if DCChallengeEngine.matchesNumericalSpec(parsedValue, spec: liveSpec) {
            let customWorked = buildCustomWorkedSolution(
                effectiveGraph: effectiveGraph,
                solution: solution,
                isResistanceQuery: isResistanceQuery,
                expectedValue: expectedValue
            )
            return SubmissionOutcome(
                isAccepted: true,
                countsAsAttempt: true,
                feedback: nil,
                advanceToNextStage: false,
                completedChallenge: true,
                resolvedSolution: solution,
                customWorkedSolution: customWorked
            )
        }

        // Non-leaking Stage 3 diagnostics
        let diagnosticMessage: String
        if parsedValue <= 0.0 {
            diagnosticMessage = isResistanceQuery
                ? "Equivalent resistance of the energized workshop must be greater than zero."
                : "Total bus current must be positive when both branches are active."
        } else if !isResistanceQuery {
            let iB1 = abs(solution.branchCurrents[lampID] ?? 0.0)
            let iB2 = abs(solution.branchCurrents[rCtrl2ID] ?? 0.0)
            if abs(parsedValue - iB1) <= 0.05 || abs(parsedValue - iB2) <= 0.05 {
                diagnosticMessage = "That accounts for only one branch; the supply feeds both parallel branches together."
            } else {
                diagnosticMessage = "Recheck the sum of lighting and control branch currents drawn from the bus."
            }
        } else {
            let rBallast = resistorOhms(ballastID, in: effectiveGraph)
            let rLamp = resistorOhms(lampID, in: effectiveGraph)
            let rCtrl1 = resistorOhms(rCtrl1ID, in: effectiveGraph)
            let rCtrl2 = resistorOhms(rCtrl2ID, in: effectiveGraph)
            let rB1 = rBallast + rLamp
            let rB2 = rCtrl1 + rCtrl2
            if abs(parsedValue - Double(rB1 + rB2)) <= 0.1 {
                diagnosticMessage = "You added the two branches in series; the lighting and control branches sit in parallel across the bus."
            } else {
                diagnosticMessage = "Reduce each branch's series sum first, then combine both branches in parallel."
            }
        }

        return SubmissionOutcome(
            isAccepted: false,
            countsAsAttempt: true,
            feedback: DiagnosticFeedback(message: diagnosticMessage, severity: .warning, countsAsAttempt: true)
        )
    }

    // MARK: - Helpers

    private static func extractCurrentTarget(
        from spec: PhysicalValidationSpec,
        componentID: ComponentID
    ) -> Double? {
        for condition in spec.conditions {
            if case .componentCurrentMagnitude(let id, let target, _) = condition, id == componentID {
                return target
            }
        }
        return nil
    }

    private static func extractVoltageTarget(
        from spec: PhysicalValidationSpec,
        nodeID: NodeID
    ) -> Double? {
        for condition in spec.conditions {
            if case .nodeVoltage(let id, let target, _) = condition, id == nodeID {
                return target
            }
        }
        return nil
    }

    private static func resistorOhms(_ id: ComponentID, in graph: CircuitGraph) -> Int {
        guard let c = graph.component(id: id), case .resistor(let ohms) = c.kind else { return 0 }
        return Int(ohms.rounded())
    }

    private static func buildCustomWorkedSolution(
        effectiveGraph: CircuitGraph,
        solution: CircuitSolution,
        isResistanceQuery: Bool,
        expectedValue: Double
    ) -> WorkedSolution {
        let vs: Int = {
            if case .dcVoltageSource(let v)? = effectiveGraph.component(id: sourceID)?.kind {
                return Int(v.rounded())
            }
            return 24
        }()
        let rBallast = resistorOhms(ballastID, in: effectiveGraph)
        let rLamp = resistorOhms(lampID, in: effectiveGraph)
        let rCtrl1 = resistorOhms(rCtrl1ID, in: effectiveGraph)
        let rCtrl2 = resistorOhms(rCtrl2ID, in: effectiveGraph)
        let rB1 = rBallast + rLamp
        let rB2 = rCtrl1 + rCtrl2
        let iB1 = abs(solution.branchCurrents[lampID] ?? 0.0)
        let iB2 = abs(solution.branchCurrents[rCtrl2ID] ?? 0.0)
        let vCtrl = solution.nodeVoltages[ctrlOutNodeID] ?? 0.0
        let iTotal = abs(solution.deliveredCurrents[sourceID] ?? (iB1 + iB2))
        let req = Double(rB1 * rB2) / Double(max(1, rB1 + rB2))

        let iB1Str = EngineeringFormatter.fixed(iB1, precision: 2)
        let iB2Str = EngineeringFormatter.fixed(iB2, precision: 2)
        let vCtrlStr = EngineeringFormatter.fixed(vCtrl, precision: 2)
        let iTotStr = EngineeringFormatter.fixed(iTotal, precision: 2)
        let reqStr = EngineeringFormatter.compact(req)

        if isResistanceQuery {
            return WorkedSolution(
                formula: "R_eq = R_B1 ∥ R_B2",
                substitution: "R_B1 = \(rB1) Ω, R_B2 = \(rB2) Ω ⇒ R_eq = (\(rB1)·\(rB2))/(\(rB1)+\(rB2)) = \(reqStr) Ω",
                resultWithUnits: "\(EngineeringFormatter.compact(expectedValue)) Ω",
                meaning: "Both restored parallel branches load the \(vs) V bus cleanly with I_total = \(iTotStr) A.",
                detailedSteps: [
                    "Stage 1 (Lighting): \(rBallast) Ω + \(rLamp) Ω = \(rB1) Ω carries \(iB1Str) A.",
                    "Stage 2 (Control): \(rCtrl1) Ω + \(rCtrl2) Ω = \(rB2) Ω sets V_ctrl = \(vCtrlStr) V at \(iB2Str) A.",
                    "Stage 3 (Workshop R_eq): \(rB1) Ω ∥ \(rB2) Ω = \(reqStr) Ω."
                ]
            )
        } else {
            return WorkedSolution(
                formula: "I_total = I_lighting + I_control",
                substitution: "I_total = \(iB1Str) A + \(iB2Str) A = \(iTotStr) A",
                resultWithUnits: "\(EngineeringFormatter.compact(expectedValue)) A",
                meaning: "Both parallel branches draw independent currents directly from the regulated \(vs) V bus.",
                detailedSteps: [
                    "Stage 1 (Lighting): \(vs) V / (\(rBallast) Ω + \(rLamp) Ω) = \(iB1Str) A.",
                    "Stage 2 (Control): R_ctrl1 = \(rCtrl1) Ω sets V_ctrl = \(vCtrlStr) V and I_control = \(iB2Str) A.",
                    "Stage 3 (Total Bus Current): I_total = \(iB1Str) A + \(iB2Str) A = \(iTotStr) A (R_eq = \(reqStr) Ω)."
                ]
            )
        }
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        parameters: CandidateParameters,
        faultKind: Stage1FaultKind,
        queryKind: Stage3QueryKind
    ) -> ChallengeInstance {
        let vsText = "\(parameters.vsVolts)"
        let ballastSolText = "\(parameters.ballastSol)"
        let rLampText = "\(parameters.rLamp)"
        let rB1Text = "\(parameters.rB1)"
        let rCtrl2Text = "\(parameters.rCtrl2)"
        let targetIFixed = EngineeringFormatter.fixed(Double(parameters.stage1TargetCurrent), precision: 2)
        let targetVFixed = EngineeringFormatter.fixed(Double(parameters.stage2TargetVoltage), precision: 2)

        // Build clean 4-option ballast tray guaranteed to contain `ballastSol`
        let ballastTrayCandidates: [Int]
        if isCanonical {
            ballastTrayCandidates = [2, 4, 6, 12]
        } else {
            let pool = [2, 3, 4, 5, 6, 8, 10, 12]
            var picked = [parameters.ballastSol]
            for val in pool where val != parameters.ballastSol && picked.count < 4 {
                picked.append(val)
            }
            ballastTrayCandidates = picked.sorted()
        }

        let ballastOptions = ballastTrayCandidates.map { ohms in
            SlotPartOption(
                id: "ballast-\(ohms)",
                label: "\(ohms) Ω",
                kind: .resistor(ohms: Double(ohms)),
                faultState: .nominal
            )
        }

        let switchOptions = [
            SlotPartOption(id: "sw-light-closed", label: "Closed Switch", kind: .idealSwitch(isClosed: true), faultState: .nominal),
            SlotPartOption(id: "sw-light-open", label: "Open Switch", kind: .idealSwitch(isClosed: false), faultState: .nominal)
        ]

        let initialSwLightClosed: Bool
        let initialBallastOhms: Int
        let initialBallastFault: ComponentFaultState
        let stage1Tier3Hint: String

        switch faultKind {
        case .openBallast:
            initialSwLightClosed = true
            initialBallastOhms = parameters.ballastSol
            initialBallastFault = .openCircuit
            stage1Tier3Hint = "With SW_light closed and R_lamp = \(rLampText) Ω, replace the open ballast so R_ballast + \(rLampText) = \(vsText) / \(parameters.stage1TargetCurrent) = \(rB1Text) Ω."
        case .openSwitchLight:
            initialSwLightClosed = false
            initialBallastOhms = parameters.ballastSol
            initialBallastFault = .nominal
            stage1Tier3Hint = "Close SW_light and verify R_ballast + \(rLampText) Ω = \(rB1Text) Ω to deliver \(targetIFixed) A."
        case .wrongBallast:
            initialSwLightClosed = true
            initialBallastOhms = ballastTrayCandidates.first(where: { $0 != parameters.ballastSol }) ?? 12
            initialBallastFault = .nominal
            stage1Tier3Hint = "Compute R_B1 = \(vsText) V / \(parameters.stage1TargetCurrent) A = \(rB1Text) Ω, then select R_ballast = \(rB1Text) − \(rLampText) Ω."
        }

        // Slider spec for R_ctrl1
        let sliderStep = isCanonical ? 4 : max(2, parameters.c)
        let sliderMin = sliderStep
        let sliderMax = isCanonical ? 24 : max(24, parameters.rCtrl1Sol + 2 * sliderStep)
        let initialCtrl1: Int = {
            if isCanonical { return 8 }
            let candidate = max(sliderMin, parameters.rCtrl1Sol - sliderStep)
            return candidate == parameters.rCtrl1Sol ? (parameters.rCtrl1Sol + sliderStep) : candidate
        }()

        let ctrl1SliderSpec = SliderParameterSpec(
            label: "CONTROL R₁",
            minValue: Double(sliderMin),
            maxValue: Double(sliderMax),
            step: Double(sliderStep),
            initialValue: Double(initialCtrl1),
            unit: .ohm
        )

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: busNodeID, label: "nBus"),
            CircuitNode(id: litANodeID, label: "nLitA"),
            CircuitNode(id: lightNodeID, label: "nLight"),
            CircuitNode(id: ctrlANodeID, label: "nCtrlA"),
            CircuitNode(id: ctrlOutNodeID, label: "nCtrlOut")
        ]

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: busNodeID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: Double(parameters.vsVolts)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: swLightID,
                label: "SW_L",
                positiveTerminal: busNodeID,
                negativeTerminal: litANodeID,
                kind: .idealSwitch(isClosed: initialSwLightClosed),
                faultState: .nominal,
                interactionRole: .replaceableSlot(SlotSpec(slotLabel: "LIGHTING SWITCH", availableOptions: switchOptions))
            ),
            CircuitComponent(
                id: ballastID,
                label: "R_b",
                positiveTerminal: litANodeID,
                negativeTerminal: lightNodeID,
                kind: .resistor(ohms: Double(initialBallastOhms)),
                faultState: initialBallastFault,
                interactionRole: .replaceableSlot(SlotSpec(slotLabel: "BALLAST RESISTOR", availableOptions: ballastOptions))
            ),
            CircuitComponent(
                id: lampID,
                label: "R_lamp",
                positiveTerminal: lightNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: Double(parameters.rLamp)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: swCtrlID,
                label: "SW_C",
                positiveTerminal: busNodeID,
                negativeTerminal: ctrlANodeID,
                kind: .idealSwitch(isClosed: false),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: rCtrl1ID,
                label: "R_c1",
                positiveTerminal: ctrlANodeID,
                negativeTerminal: ctrlOutNodeID,
                kind: .resistor(ohms: Double(initialCtrl1)),
                faultState: .nominal,
                interactionRole: .slider(ctrl1SliderSpec)
            ),
            CircuitComponent(
                id: rCtrl2ID,
                label: "R_c2",
                positiveTerminal: ctrlOutNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: Double(parameters.rCtrl2)),
                faultState: .nominal,
                interactionRole: .fixed
            )
        ]

        let probes = [
            CircuitProbe(
                id: lampCurrentProbeID,
                label: "I_lamp",
                unit: .ampere,
                kind: .componentCurrent(componentID: lampID),
                displayPrecision: 2,
                showLiveInPreview: true
            ),
            CircuitProbe(
                id: ctrlVoltageProbeID,
                label: "V_ctrl",
                unit: .volt,
                kind: .nodeVoltage(node: ctrlOutNodeID, reference: .ground),
                displayPrecision: 2,
                showLiveInPreview: true
            ),
            CircuitProbe(
                id: totalCurrentProbeID,
                label: "I_total",
                unit: .ampere,
                kind: .componentDeliveredCurrent(componentID: sourceID),
                displayPrecision: 2,
                showLiveInPreview: false
            ),
            CircuitProbe(
                id: eqResistanceProbeID,
                label: "R_eq",
                unit: .ohm,
                kind: .equivalentResistance(nodeA: busNodeID, nodeB: .ground),
                displayPrecision: 2,
                showLiveInPreview: false
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                busNodeID: SchematicPoint(x: 0.19, y: 0.18),
                litANodeID: SchematicPoint(x: 0.44, y: 0.50),
                lightNodeID: SchematicPoint(x: 0.71, y: 0.50),
                ctrlANodeID: SchematicPoint(x: 0.46, y: 0.18),
                ctrlOutNodeID: SchematicPoint(x: 0.85, y: 0.18),
                .ground: SchematicPoint(x: 0.48, y: 0.84)
            ],
            wireSegments: [
                // Supply trunk
                WireSegment(
                    id: "wire-vs-top",
                    points: [
                        SchematicPoint(x: 0.11, y: 0.36),
                        SchematicPoint(x: 0.11, y: 0.18),
                        SchematicPoint(x: 0.19, y: 0.18)
                    ],
                    associatedComponentID: sourceID
                ),
                WireSegment(
                    id: "wire-vs-bottom",
                    points: [
                        SchematicPoint(x: 0.19, y: 0.84),
                        SchematicPoint(x: 0.11, y: 0.84),
                        SchematicPoint(x: 0.11, y: 0.64)
                    ],
                    associatedComponentID: sourceID
                ),
                // Lighting branch (branchGroupID = "lighting")
                WireSegment(
                    id: "wire-light-tap",
                    points: [
                        SchematicPoint(x: 0.19, y: 0.18),
                        SchematicPoint(x: 0.19, y: 0.50),
                        SchematicPoint(x: 0.21, y: 0.50)
                    ],
                    branchGroupID: "lighting"
                ),
                WireSegment(
                    id: "wire-light-mid",
                    points: [
                        SchematicPoint(x: 0.35, y: 0.50),
                        SchematicPoint(x: 0.53, y: 0.50)
                    ],
                    branchGroupID: "lighting"
                ),
                WireSegment(
                    id: "wire-light-corner",
                    points: [
                        SchematicPoint(x: 0.67, y: 0.50),
                        SchematicPoint(x: 0.71, y: 0.50),
                        SchematicPoint(x: 0.71, y: 0.57)
                    ],
                    branchGroupID: "lighting"
                ),
                WireSegment(
                    id: "wire-light-return",
                    points: [
                        SchematicPoint(x: 0.71, y: 0.77),
                        SchematicPoint(x: 0.71, y: 0.84),
                        SchematicPoint(x: 0.19, y: 0.84)
                    ],
                    branchGroupID: "lighting"
                ),
                // Control branch (branchGroupID = "control")
                WireSegment(
                    id: "wire-ctrl-tap",
                    points: [
                        SchematicPoint(x: 0.19, y: 0.18),
                        SchematicPoint(x: 0.22, y: 0.18)
                    ],
                    branchGroupID: "control"
                ),
                WireSegment(
                    id: "wire-ctrl-mid",
                    points: [
                        SchematicPoint(x: 0.38, y: 0.18),
                        SchematicPoint(x: 0.55, y: 0.18)
                    ],
                    branchGroupID: "control"
                ),
                WireSegment(
                    id: "wire-ctrl-corner",
                    points: [
                        SchematicPoint(x: 0.73, y: 0.18),
                        SchematicPoint(x: 0.85, y: 0.18),
                        SchematicPoint(x: 0.85, y: 0.38)
                    ],
                    branchGroupID: "control"
                ),
                WireSegment(
                    id: "wire-ctrl-return",
                    points: [
                        SchematicPoint(x: 0.85, y: 0.64),
                        SchematicPoint(x: 0.85, y: 0.84),
                        SchematicPoint(x: 0.71, y: 0.84)
                    ],
                    branchGroupID: "control"
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.11, y: 0.50),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true
                ),
                swLightID: ComponentLayout(
                    center: SchematicPoint(x: 0.28, y: 0.50),
                    span: 0.14,
                    orientation: .horizontal,
                    labelAnchor: .top,
                    branchGroupID: "lighting"
                ),
                ballastID: ComponentLayout(
                    center: SchematicPoint(x: 0.60, y: 0.50),
                    span: 0.14,
                    orientation: .horizontal,
                    labelAnchor: .top,
                    branchGroupID: "lighting"
                ),
                lampID: ComponentLayout(
                    center: SchematicPoint(x: 0.71, y: 0.67),
                    span: 0.20,
                    orientation: .vertical,
                    labelAnchor: .left,
                    branchGroupID: "lighting"
                ),
                swCtrlID: ComponentLayout(
                    center: SchematicPoint(x: 0.30, y: 0.18),
                    span: 0.16,
                    orientation: .horizontal,
                    labelAnchor: .top,
                    branchGroupID: "control"
                ),
                rCtrl1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.64, y: 0.18),
                    span: 0.18,
                    orientation: .horizontal,
                    labelAnchor: .top,
                    branchGroupID: "control"
                ),
                rCtrl2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.85, y: 0.51),
                    span: 0.26,
                    orientation: .vertical,
                    labelAnchor: .right,
                    branchGroupID: "control"
                )
            ],
            junctionPoints: [
                SchematicPoint(x: 0.19, y: 0.18),
                SchematicPoint(x: 0.71, y: 0.84)
            ],
            annotations: [
                SchematicAnnotation(
                    id: "vctrl-node",
                    text: "V_ctrl",
                    position: SchematicPoint(x: 0.88, y: 0.12),
                    style: .nodeLabel
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-10-\(seed)",
            groundNode: .ground,
            nodes: nodes,
            components: components,
            probes: probes,
            presentation: presentation
        )

        // Stage 1: Repair Lighting Branch
        let stage1 = ChallengeStage(
            stageIndex: 0,
            title: "REPAIR LIGHTING",
            objectiveText: "Restore \(targetIFixed) A to the lighting lamp (R_lamp = \(rLampText) Ω).",
            primaryButtonTitle: "RESTORE POWER",
            editableComponentIDs: [swLightID, ballastID],
            lockedComponentIDs: [lampID, swCtrlID, rCtrl1ID, rCtrl2ID],
            entryOverrides: [:],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [ctrlVoltageProbeID, totalCurrentProbeID, eqResistanceProbeID],
            liveReadoutProbeIDs: [lampCurrentProbeID],
            validationPolicy: .physicalCondition(
                PhysicalValidationSpec(
                    conditions: [
                        .componentConducting(componentID: swLightID),
                        .componentNotShorted(componentID: ballastID),
                        .componentCurrentMagnitude(
                            componentID: lampID,
                            targetAmperes: Double(parameters.stage1TargetCurrent),
                            tolerance: ToleranceSpec(absolute: 0.02, relative: 0.005)
                        )
                    ]
                )
            ),
            hints: [
                HintTier(
                    tier: 1,
                    title: "INTUITION",
                    body: "The lighting branch receives \(vsText) V across SW_light, R_ballast, and R_lamp in series."
                ),
                HintTier(
                    tier: 2,
                    title: "METHOD",
                    body: "Use Ohm's Law for the branch: total lighting resistance must satisfy R_ballast + R_lamp = V_s / I_lamp."
                ),
                HintTier(
                    tier: 3,
                    title: "GUIDED STEP",
                    body: stage1Tier3Hint
                )
            ]
        )

        // Stage 2: Calibrate Control Branch
        let stage2 = ChallengeStage(
            stageIndex: 1,
            title: "CALIBRATE CONTROL",
            objectiveText: "Calibrate R_ctrl1 so control voltage V_ctrl = \(targetVFixed) V.",
            primaryButtonTitle: "ENERGIZE",
            editableComponentIDs: [rCtrl1ID],
            lockedComponentIDs: [swLightID, ballastID, lampID, swCtrlID, rCtrl2ID],
            entryOverrides: [
                swCtrlID: ComponentOverride(kind: .idealSwitch(isClosed: true), faultState: .nominal)
            ],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [totalCurrentProbeID, eqResistanceProbeID],
            liveReadoutProbeIDs: [ctrlVoltageProbeID, lampCurrentProbeID],
            validationPolicy: .physicalCondition(
                PhysicalValidationSpec(
                    conditions: [
                        .componentCurrentMagnitude(
                            componentID: lampID,
                            targetAmperes: Double(parameters.stage1TargetCurrent),
                            tolerance: ToleranceSpec(absolute: 0.02, relative: 0.005)
                        ),
                        .nodeVoltage(
                            nodeID: ctrlOutNodeID,
                            targetVolts: Double(parameters.stage2TargetVoltage),
                            tolerance: ToleranceSpec(absolute: 0.05, relative: 0.0)
                        )
                    ]
                )
            ),
            hints: [
                HintTier(
                    tier: 1,
                    title: "INTUITION",
                    body: "R_ctrl1 and R_ctrl2 form a voltage divider across the \(vsText) V bus without disturbing the lighting branch."
                ),
                HintTier(
                    tier: 2,
                    title: "METHOD",
                    body: "V_ctrl = V_s · R_ctrl2 / (R_ctrl1 + R_ctrl2). Increasing R_ctrl1 lowers V_ctrl."
                ),
                HintTier(
                    tier: 3,
                    title: "GUIDED STEP",
                    body: "Set R_ctrl1 so \(rCtrl2Text) / (R_ctrl1 + \(rCtrl2Text)) = \(targetVFixed) / \(vsText)."
                )
            ]
        )

        // Stage 3: Verify Complete Workshop
        let stage3Objective: String
        let stage3Unit: EngineeringUnit
        let stage3Expected: Double
        let stage3Hints: [HintTier]

        switch queryKind {
        case .totalCurrent:
            stage3Objective = "Verify total supply current I_total delivered by the \(vsText) V bus."
            stage3Unit = .ampere
            stage3Expected = Double(parameters.stage3ExpectedCurrent)
            stage3Hints = [
                HintTier(
                    tier: 1,
                    title: "INTUITION",
                    body: "The \(vsText) V bus feeds the lighting and control branches in parallel, so total current is their sum."
                ),
                HintTier(
                    tier: 2,
                    title: "METHOD",
                    body: "Apply KCL at the bus: I_total = I_lighting + I_control, where each branch current equals V_s / R_branch."
                ),
                HintTier(
                    tier: 3,
                    title: "GUIDED STEP",
                    body: "Compute \(vsText) / (\(ballastSolText) + \(rLampText)) + \(vsText) / (\(parameters.rCtrl1Sol) + \(rCtrl2Text))."
                )
            ]
        case .equivalentResistance:
            stage3Objective = "Verify total equivalent resistance R_eq seen by the \(vsText) V bus."
            stage3Unit = .ohm
            stage3Expected = Double(parameters.stage3ExpectedReq)
            stage3Hints = [
                HintTier(
                    tier: 1,
                    title: "INTUITION",
                    body: "With both branches closed across the bus, the two series branches combine in parallel."
                ),
                HintTier(
                    tier: 2,
                    title: "METHOD",
                    body: "Sum each branch first (R_B1 and R_B2), then apply R_eq = (R_B1 · R_B2) / (R_B1 + R_B2)."
                ),
                HintTier(
                    tier: 3,
                    title: "GUIDED STEP",
                    body: "Combine \(rB1Text) Ω in parallel with \(parameters.rB2) Ω."
                )
            ]
        }

        let stage3 = ChallengeStage(
            stageIndex: 2,
            title: "SYSTEM VERIFICATION",
            objectiveText: stage3Objective,
            primaryButtonTitle: "VERIFY",
            editableComponentIDs: [],
            lockedComponentIDs: [swLightID, ballastID, lampID, swCtrlID, rCtrl1ID, rCtrl2ID],
            entryOverrides: [:],
            usesNumericKeypad: true,
            keypadUnit: stage3Unit,
            keypadAllowsSign: false,
            hiddenProbeIDs: [lampCurrentProbeID, ctrlVoltageProbeID, totalCurrentProbeID, eqResistanceProbeID],
            liveReadoutProbeIDs: [],
            validationPolicy: .numericalAnswer(
                NumericalValidationSpec(
                    expectedValue: stage3Expected,
                    unit: stage3Unit,
                    displayPrecision: 2,
                    roundingPolicy: .exactOrTerminating,
                    tolerance: ToleranceSpec(absolute: 0.01, relative: 0.005)
                )
            ),
            hints: stage3Hints
        )

        let defaultSolution: WorkedSolution
        if queryKind == .equivalentResistance {
            defaultSolution = WorkedSolution(
                formula: "R_eq = R_B1 ∥ R_B2",
                substitution: "R_B1 = \(rB1Text) Ω, R_B2 = \(parameters.rB2) Ω ⇒ R_eq = \(parameters.stage3ExpectedReq) Ω",
                resultWithUnits: "\(parameters.stage3ExpectedReq) Ω",
                meaning: "Both restored parallel branches load the \(vsText) V bus cleanly.",
                detailedSteps: [
                    "Stage 1 (Lighting): \(ballastSolText) Ω + \(rLampText) Ω = \(rB1Text) Ω carries \(targetIFixed) A.",
                    "Stage 2 (Control): \(parameters.rCtrl1Sol) Ω + \(rCtrl2Text) Ω = \(parameters.rB2) Ω sets V_ctrl = \(targetVFixed) V.",
                    "Stage 3 (Workshop R_eq): \(rB1Text) Ω ∥ \(parameters.rB2) Ω = \(parameters.stage3ExpectedReq) Ω."
                ]
            )
        } else {
            defaultSolution = WorkedSolution(
                formula: "I_total = I_lighting + I_control",
                substitution: "I_total = \(targetIFixed) A + 1.00 A = \(EngineeringFormatter.fixed(Double(parameters.stage3ExpectedCurrent), precision: 2)) A",
                resultWithUnits: "\(parameters.stage3ExpectedCurrent) A",
                meaning: "Both parallel branches draw independent currents directly from the regulated \(vsText) V bus.",
                detailedSteps: [
                    "Stage 1 (Lighting): \(vsText) V / (\(ballastSolText) Ω + \(rLampText) Ω) = \(targetIFixed) A.",
                    "Stage 2 (Control): R_ctrl1 = \(parameters.rCtrl1Sol) Ω sets V_ctrl = \(targetVFixed) V and I_control = 1.00 A.",
                    "Stage 3 (Total Bus Current): I_total = \(parameters.stage3ExpectedCurrent) A (R_eq = \(parameters.stage3ExpectedReq) Ω)."
                ]
            )
        }

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "RESTORE THE WORKSHOP",
            topicTitle: "Restore the Workshop",
            mode: .multiStage,
            baseGraph: baseGraph,
            stages: [stage1, stage2, stage3],
            workedSolution: defaultSolution
        )
    }
}
