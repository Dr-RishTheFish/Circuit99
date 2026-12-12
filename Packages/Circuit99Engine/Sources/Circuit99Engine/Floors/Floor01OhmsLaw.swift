import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 01: Ohm's Law.
public enum Floor01OhmsLaw {
    public static let floorID = 1
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1001
    public static let defaultSeededReplaySeed: UInt64 = 2001

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let resistorID = ComponentID(rawValue: "R1")
    public static let topNodeID = NodeID(rawValue: "nTop")
    public static let currentProbeID = "I_R1"

    private struct CandidateParameters: Sendable {
        let targetCurrent: Double
        let solutionResistance: Int
        let sourceVoltage: Int
    }

    private static let candidatePool: [CandidateParameters] = {
        let currents = [1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0]
        let resistances = [2, 3, 4, 5, 6, 8, 9, 10, 12]
        var pool: [CandidateParameters] = []
        for iTarget in currents {
            for rSol in resistances {
                let vRaw = iTarget * Double(rSol)
                let vRounded = vRaw.rounded()
                if abs(vRaw - vRounded) < 1e-9 {
                    let vInt = Int(vRounded)
                    if (6...48).contains(vInt) {
                        pool.append(
                            CandidateParameters(
                                targetCurrent: iTarget,
                                solutionResistance: rSol,
                                sourceVoltage: vInt
                            )
                        )
                    }
                }
            }
        }
        return pool
    }()

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                sourceVoltage: 12,
                targetCurrent: 3.0,
                solutionResistance: 4,
                initialResistance: 12,
                maxResistance: 24
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let picked = rng.pick(from: candidatePool) ?? CandidateParameters(
            targetCurrent: 3.0,
            solutionResistance: 4,
            sourceVoltage: 12
        )

        let maxResistance = max(24, 2 * picked.solutionResistance)
        let preferredInitials = (2...maxResistance).filter { abs($0 - picked.solutionResistance) >= 2 }
        let fallbackInitials = (1...maxResistance).filter { $0 != picked.solutionResistance }
        let initialResistance = rng.pick(from: preferredInitials)
            ?? rng.pick(from: fallbackInitials)
            ?? (picked.solutionResistance == 12 ? 6 : 12)

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            sourceVoltage: picked.sourceVoltage,
            targetCurrent: picked.targetCurrent,
            solutionResistance: picked.solutionResistance,
            initialResistance: initialResistance,
            maxResistance: maxResistance
        )
    }

    public static func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        let effectiveGraph = instance.baseGraph.applying(overrides: workingState.componentOverrides)
        let solveResult = solver.solve(effectiveGraph)

        guard case .solved(let solution) = solveResult else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(
                    message: "The loop path is interrupted; maintain a continuous closed circuit.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }

        guard let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let targetCondition = physicalSpec.conditions.first,
              case .componentCurrentMagnitude(let compID, let targetAmperes, let tolerance) = targetCondition
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Floor 01 stage specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let measuredCurrent = abs(solution.branchCurrents[compID] ?? 0.0)
        if tolerance.matches(actual: measuredCurrent, expected: targetAmperes) {
            return SubmissionOutcome(
                isAccepted: true,
                countsAsAttempt: true,
                feedback: nil,
                advanceToNextStage: false,
                completedChallenge: true,
                resolvedSolution: solution,
                customWorkedSolution: instance.workedSolution
            )
        }

        let measuredText = EngineeringFormatter.fixed(measuredCurrent, precision: 2)
        let targetText = EngineeringFormatter.compact(targetAmperes)
        let message: String
        if measuredCurrent < targetAmperes {
            message = "Measured \(measuredText) A — current is below the \(targetText) A target. Lower the resistance."
        } else {
            message = "Measured \(measuredText) A — current exceeds the \(targetText) A target. Increase the resistance."
        }

        return SubmissionOutcome(
            isAccepted: false,
            countsAsAttempt: true,
            feedback: DiagnosticFeedback(
                message: message,
                severity: .warning,
                countsAsAttempt: true
            )
        )
    }

    public static func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState
    ) -> ChallengeWorkingState {
        var next = workingState

        guard let vsComponent = instance.baseGraph.component(id: sourceID),
              case .dcVoltageSource(let volts) = vsComponent.kind,
              let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let condition = physicalSpec.conditions.first,
              case .componentCurrentMagnitude(_, let targetAmperes, _) = condition,
              targetAmperes > 0
        else {
            return next
        }

        var targetOhms = volts / targetAmperes
        if let r1Component = instance.baseGraph.component(id: resistorID),
           case .slider(let spec) = r1Component.interactionRole {
            targetOhms = DCChallengeEngine.snapSliderValue(targetOhms, spec: spec)
        }

        next.componentOverrides[resistorID] = ComponentOverride(
            kind: .resistor(ohms: targetOhms),
            faultState: .nominal
        )
        return next
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        sourceVoltage: Int,
        targetCurrent: Double,
        solutionResistance: Int,
        initialResistance: Int,
        maxResistance: Int
    ) -> ChallengeInstance {
        let vDouble = Double(sourceVoltage)
        let rInitDouble = Double(initialResistance)
        let rMaxDouble = Double(maxResistance)

        let vsText = "\(sourceVoltage)"
        let targetText = EngineeringFormatter.compact(targetCurrent)
        let targetFixedText = EngineeringFormatter.fixed(targetCurrent, precision: 2)
        let rSolText = "\(solutionResistance)"

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: topNodeID, label: "nTop")
        ]

        let sliderSpec = SliderParameterSpec(
            label: "RESISTANCE",
            minValue: 1.0,
            maxValue: rMaxDouble,
            step: 1.0,
            initialValue: rInitDouble,
            unit: .ohm
        )

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: vDouble),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: resistorID,
                label: "R₁",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: rInitDouble),
                faultState: .nominal,
                interactionRole: .slider(sliderSpec)
            )
        ]

        let probes = [
            CircuitProbe(
                id: currentProbeID,
                label: "I",
                unit: .ampere,
                kind: .componentCurrent(componentID: resistorID),
                displayPrecision: 2,
                showLiveInPreview: true
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                topNodeID: SchematicPoint(x: 0.50, y: 0.20),
                .ground: SchematicPoint(x: 0.50, y: 0.80)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-top-rail",
                    points: [
                        SchematicPoint(x: 0.22, y: 0.36),
                        SchematicPoint(x: 0.22, y: 0.20),
                        SchematicPoint(x: 0.78, y: 0.20),
                        SchematicPoint(x: 0.78, y: 0.35)
                    ],
                    associatedComponentID: resistorID
                ),
                WireSegment(
                    id: "wire-bottom-rail",
                    points: [
                        SchematicPoint(x: 0.78, y: 0.65),
                        SchematicPoint(x: 0.78, y: 0.80),
                        SchematicPoint(x: 0.22, y: 0.80),
                        SchematicPoint(x: 0.22, y: 0.64)
                    ],
                    associatedComponentID: resistorID
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.22, y: 0.50),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true
                ),
                resistorID: ComponentLayout(
                    center: SchematicPoint(x: 0.78, y: 0.50),
                    span: 0.30,
                    orientation: .vertical,
                    labelAnchor: .right,
                    showCurrentArrow: true,
                    currentArrowDirection: .forward
                )
            ],
            junctionPoints: [],
            annotations: []
        )

        let baseGraph = CircuitGraph(
            id: "floor-01-\(seed)",
            groundNode: .ground,
            nodes: nodes,
            components: components,
            probes: probes,
            presentation: presentation
        )

        let hints = [
            HintTier(
                tier: 1,
                title: "INTUITION",
                body: "With source voltage fixed, lowering resistance lets more current flow; raising resistance restricts it."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Ohm's Law relates voltage, current, and resistance: V = I · R, so R = V / I."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Divide the \(vsText) V source by the \(targetText) A target current to find the required resistance."
            )
        ]

        let validationPolicy = AnswerValidationPolicy.physicalCondition(
            PhysicalValidationSpec(
                conditions: [
                    .componentCurrentMagnitude(
                        componentID: resistorID,
                        targetAmperes: targetCurrent,
                        tolerance: ToleranceSpec(absolute: 0.01, relative: 0.005)
                    )
                ]
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "OHM'S LAW",
            objectiveText: "Set the resistance to deliver \(targetText) A.",
            primaryButtonTitle: "RESTORE POWER",
            editableComponentIDs: [resistorID],
            lockedComponentIDs: [],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [],
            liveReadoutProbeIDs: [currentProbeID],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = WorkedSolution(
            formula: "V = IR",
            substitution: "R = \(vsText) V / \(targetText) A = \(rSolText) Ω",
            resultWithUnits: "\(rSolText) Ω",
            meaning: "At \(rSolText) Ω, a \(vsText) V source drives exactly \(targetFixedText) A around the loop.",
            detailedSteps: [
                "Apply Ohm's Law across the loop resistor: I = V / R.",
                "Rearrange to solve for resistance: R = V / I.",
                "Substitute V = \(vsText) V and I = \(targetText) A: R = \(rSolText) Ω."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "OHM'S LAW",
            topicTitle: "Ohm's Law",
            mode: .tuning,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
