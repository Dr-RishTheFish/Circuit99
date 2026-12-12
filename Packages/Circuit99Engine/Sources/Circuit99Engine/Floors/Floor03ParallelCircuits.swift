import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 03: Parallel Circuits.
public enum Floor03ParallelCircuits {
    public static let floorID = 3
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1003
    public static let defaultSeededReplaySeed: UInt64 = 2003

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let resistor1ID = ComponentID(rawValue: "R1")
    public static let resistor2ID = ComponentID(rawValue: "R2")
    public static let topNodeID = NodeID(rawValue: "nTop")
    public static let reqProbeID = "R_eq"
    public static let totalCurrentProbeID = "I_total"

    private struct CandidateParameters: Sendable {
        let r1: Int
        let r2: Int
        let req: Int
        let sourceVoltage: Int
    }

    private static let candidatePool: [CandidateParameters] = {
        let multipliers = [2, 3, 4, 5]
        let factors = [1, 2, 3, 4, 5, 6]
        let voltages = [12, 18, 24, 36]
        var pool: [CandidateParameters] = []
        for m in multipliers {
            for c in factors {
                let req = c * (m - 1)
                let r1 = m * c * (m - 1)
                let r2 = m * c
                guard (3...60).contains(r1), (3...60).contains(r2) else { continue }
                for vs in voltages {
                    pool.append(CandidateParameters(r1: r1, r2: r2, req: req, sourceVoltage: vs))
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
                r1: 6,
                r2: 3,
                expectedReq: 2
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let picked = rng.pick(from: candidatePool) ?? CandidateParameters(
            r1: 6,
            r2: 3,
            req: 2,
            sourceVoltage: 12
        )

        let swapOrder = picked.r1 != picked.r2 && rng.nextIndex(upperBound: 2) == 1
        let r1 = swapOrder ? picked.r2 : picked.r1
        let r2 = swapOrder ? picked.r1 : picked.r2

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            sourceVoltage: picked.sourceVoltage,
            r1: r1,
            r2: r2,
            expectedReq: picked.req
        )
    }

    public static func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        guard let stage = instance.stages.first,
              case .numericalAnswer(let spec) = stage.validationPolicy
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Floor 03 stage specification.",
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

        if DCChallengeEngine.matchesNumericalSpec(parsedValue, spec: spec) {
            let effectiveGraph = instance.baseGraph.applying(overrides: workingState.componentOverrides)
            let solveResult = solver.solve(effectiveGraph)
            return SubmissionOutcome(
                isAccepted: true,
                countsAsAttempt: true,
                feedback: nil,
                advanceToNextStage: false,
                completedChallenge: true,
                resolvedSolution: solveResult.solution,
                customWorkedSolution: instance.workedSolution
            )
        }

        let r1 = resistorValue(resistor1ID, in: instance.baseGraph) ?? 6.0
        let r2 = resistorValue(resistor2ID, in: instance.baseGraph) ?? 3.0
        let seriesSum = r1 + r2
        let seriesTolerance = max(0.05, 0.015 * seriesSum)
        let smallestBranch = min(r1, r2)

        let diagnosticMessage: String
        if parsedValue <= 0.0 {
            diagnosticMessage = "Equivalent resistance must be positive."
        } else if abs(parsedValue - seriesSum) <= seriesTolerance {
            diagnosticMessage = "That is the series sum; parallel branches share voltage and reduce total opposition."
        } else if parsedValue >= smallestBranch - 1e-6 {
            let minText = EngineeringFormatter.compact(smallestBranch)
            diagnosticMessage = "Parallel equivalent resistance must be strictly less than the smallest branch (\(minText) Ω)."
        } else {
            diagnosticMessage = "Recheck how the two parallel conductances combine across the shared nodes."
        }

        return SubmissionOutcome(
            isAccepted: false,
            countsAsAttempt: true,
            feedback: DiagnosticFeedback(
                message: diagnosticMessage,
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
        guard let stage = instance.stages.first,
              case .numericalAnswer(let spec) = stage.validationPolicy
        else {
            return next
        }
        next.numericalInput = EngineeringFormatter.compact(spec.expectedValue, maxPrecision: 2)
        return next
    }

    private static func resistorValue(_ id: ComponentID, in graph: CircuitGraph) -> Double? {
        guard let component = graph.component(id: id),
              case .resistor(let ohms) = component.kind
        else {
            return nil
        }
        return ohms
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        sourceVoltage: Int,
        r1: Int,
        r2: Int,
        expectedReq: Int
    ) -> ChallengeInstance {
        let reqDouble = Double(expectedReq)
        let totalCurrent = Double(sourceVoltage) / reqDouble
        let minBranch = min(r1, r2)

        let vsText = "\(sourceVoltage)"
        let r1Text = "\(r1)"
        let r2Text = "\(r2)"
        let reqText = "\(expectedReq)"
        let minText = "\(minBranch)"
        let totalCurrentFixed = EngineeringFormatter.fixed(totalCurrent, precision: 2)

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: topNodeID, label: "nTop")
        ]

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: Double(sourceVoltage)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: resistor1ID,
                label: "R₁",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: Double(r1)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: resistor2ID,
                label: "R₂",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: Double(r2)),
                faultState: .nominal,
                interactionRole: .fixed
            )
        ]

        let probes = [
            CircuitProbe(
                id: reqProbeID,
                label: "R_eq",
                unit: .ohm,
                kind: .equivalentResistance(nodeA: topNodeID, nodeB: .ground),
                displayPrecision: 2,
                showLiveInPreview: false
            ),
            CircuitProbe(
                id: totalCurrentProbeID,
                label: "I_total",
                unit: .ampere,
                kind: .componentDeliveredCurrent(componentID: sourceID),
                displayPrecision: 2,
                showLiveInPreview: false
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                topNodeID: SchematicPoint(x: 0.46, y: 0.22),
                .ground: SchematicPoint(x: 0.46, y: 0.78)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-top-bus",
                    points: [
                        SchematicPoint(x: 0.12, y: 0.36),
                        SchematicPoint(x: 0.12, y: 0.22),
                        SchematicPoint(x: 0.83, y: 0.22),
                        SchematicPoint(x: 0.83, y: 0.35)
                    ],
                    associatedComponentID: resistor2ID
                ),
                WireSegment(
                    id: "wire-r1-top",
                    points: [
                        SchematicPoint(x: 0.46, y: 0.22),
                        SchematicPoint(x: 0.46, y: 0.35)
                    ],
                    associatedComponentID: resistor1ID
                ),
                WireSegment(
                    id: "wire-r1-bottom",
                    points: [
                        SchematicPoint(x: 0.46, y: 0.65),
                        SchematicPoint(x: 0.46, y: 0.78)
                    ],
                    associatedComponentID: resistor1ID
                ),
                WireSegment(
                    id: "wire-bottom-bus",
                    points: [
                        SchematicPoint(x: 0.83, y: 0.65),
                        SchematicPoint(x: 0.83, y: 0.78),
                        SchematicPoint(x: 0.12, y: 0.78),
                        SchematicPoint(x: 0.12, y: 0.64)
                    ],
                    associatedComponentID: resistor2ID
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.12, y: 0.50),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true
                ),
                resistor1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.46, y: 0.50),
                    span: 0.30,
                    orientation: .vertical,
                    labelAnchor: .right
                ),
                resistor2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.83, y: 0.50),
                    span: 0.30,
                    orientation: .vertical,
                    labelAnchor: .right
                )
            ],
            junctionPoints: [
                SchematicPoint(x: 0.46, y: 0.22),
                SchematicPoint(x: 0.46, y: 0.78)
            ],
            annotations: [
                SchematicAnnotation(
                    id: "req-label",
                    text: "R_eq",
                    position: SchematicPoint(x: 0.30, y: 0.45),
                    style: .nodeLabel
                ),
                SchematicAnnotation(
                    id: "req-badge",
                    text: "?",
                    position: SchematicPoint(x: 0.30, y: 0.56),
                    style: .targetBadge
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-03-\(seed)",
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
                body: "Parallel branches provide multiple current paths, lowering total resistance below the smallest branch."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Combine parallel conductances: 1/R_eq = 1/R₁ + 1/R₂, or R_eq = (R₁ · R₂) / (R₁ + R₂)."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Compute (\(r1Text) · \(r2Text)) ÷ (\(r1Text) + \(r2Text))."
            )
        ]

        let validationPolicy = AnswerValidationPolicy.numericalAnswer(
            NumericalValidationSpec(
                expectedValue: reqDouble,
                unit: .ohm,
                displayPrecision: 2,
                roundingPolicy: .exactOrTerminating,
                tolerance: ToleranceSpec(absolute: 0.005, relative: 0.005)
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "PARALLEL CIRCUITS",
            objectiveText: "Calculate the total equivalent resistance between the source terminals.",
            primaryButtonTitle: "VERIFY",
            editableComponentIDs: [],
            lockedComponentIDs: [],
            usesNumericKeypad: true,
            keypadUnit: .ohm,
            keypadAllowsSign: false,
            hiddenProbeIDs: [reqProbeID, totalCurrentProbeID],
            liveReadoutProbeIDs: [],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = WorkedSolution(
            formula: "1/R_eq = 1/R₁ + 1/R₂",
            substitution: "R_eq = (\(r1Text) · \(r2Text)) / (\(r1Text) + \(r2Text)) = \(reqText) Ω (I_total = \(totalCurrentFixed) A)",
            resultWithUnits: "\(reqText) Ω",
            meaning: "Sharing voltage across two paths lowers total resistance below \(minText) Ω.",
            detailedSteps: [
                "R₁ and R₂ share the exact same top node and ground node, placing them in parallel.",
                "Apply product-over-sum: R_eq = (\(r1Text) · \(r2Text)) / (\(r1Text) + \(r2Text)) = \(reqText) Ω.",
                "Total source current: I_total = \(vsText) V / \(reqText) Ω = \(totalCurrentFixed) A."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "PARALLEL CIRCUITS",
            topicTitle: "Parallel Circuits",
            mode: .analysis,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
