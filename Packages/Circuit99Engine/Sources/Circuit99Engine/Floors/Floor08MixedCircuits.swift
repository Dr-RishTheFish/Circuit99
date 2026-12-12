import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 08: Mixed Circuits.
public enum Floor08MixedCircuits {
    public static let floorID = 8
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1008
    public static let defaultSeededReplaySeed: UInt64 = 2008

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let resistor1ID = ComponentID(rawValue: "R1")
    public static let resistor2ID = ComponentID(rawValue: "R2")
    public static let resistor3ID = ComponentID(rawValue: "R3")
    public static let nInID = NodeID(rawValue: "nIn")
    public static let nMidID = NodeID(rawValue: "nMid")
    public static let reqProbeID = "R_eq"
    public static let totalCurrentProbeID = "I_total"

    private enum TopologyPattern: Sendable {
        case seriesPlusParallel // R1 + (R2 || R3)
        case seriesInParallelWithBranch // (R1 + R2) || R3
    }

    private struct CandidateParameters: Sendable {
        let pattern: TopologyPattern
        let r1: Int
        let r2: Int
        let r3: Int
        let intermediate: Int
        let req: Int
        let sourceVoltage: Int
    }

    private static let patternAPool: [CandidateParameters] = {
        var pool: [CandidateParameters] = []
        let multipliers = [3, 4, 5]
        let factors = [1, 2, 3, 4, 5]
        let seriesValues = [2, 3, 4, 5, 6, 8, 10, 12, 15, 18, 20]
        let voltages = [12, 18, 24, 30, 36]

        // Pattern A: R1 + (R2 || R3)
        for m in multipliers {
            for c in factors {
                let r2 = m * c * (m - 1)
                let r3 = m * c
                let r23 = c * (m - 1)
                guard (3...60).contains(r2), (3...60).contains(r3) else { continue }
                for r1 in seriesValues {
                    let req = r1 + r23
                    let vs = voltages[(r1 + c) % voltages.count]
                    pool.append(
                        CandidateParameters(
                            pattern: .seriesPlusParallel,
                            r1: r1,
                            r2: r2,
                            r3: r3,
                            intermediate: r23,
                            req: req,
                            sourceVoltage: vs
                        )
                    )
                }
            }
        }
        return pool
    }()

    private static let patternBPool: [CandidateParameters] = {
        var pool: [CandidateParameters] = []
        let multipliers = [3, 4, 5]
        let factors = [1, 2, 3, 4, 5]
        let voltages = [12, 18, 24, 30, 36]

        // Pattern B: (R1 + R2) || R3
        for m in multipliers {
            for c in factors {
                let rSeries = m * c * (m - 1)
                let r3 = m * c
                let req = c * (m - 1)
                guard rSeries >= 4, (3...60).contains(rSeries), (3...60).contains(r3) else { continue }

                let splitLow = max(2, rSeries / 3)
                let splitHalf = rSeries / 2
                let candidateR1s = Array(Set([splitLow, splitHalf, rSeries - splitLow]))
                    .filter { $0 >= 1 && (rSeries - $0) >= 1 }
                    .sorted()
                for r1 in candidateR1s {
                    let r2 = rSeries - r1
                    let vs = voltages[(r1 + r3) % voltages.count]
                    pool.append(
                        CandidateParameters(
                            pattern: .seriesInParallelWithBranch,
                            r1: r1,
                            r2: r2,
                            r3: r3,
                            intermediate: rSeries,
                            req: req,
                            sourceVoltage: vs
                        )
                    )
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
                parameters: CandidateParameters(
                    pattern: .seriesPlusParallel,
                    r1: 4,
                    r2: 6,
                    r3: 3,
                    intermediate: 2,
                    req: 6,
                    sourceVoltage: 18
                )
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let usePatternB = rng.nextIndex(upperBound: 2) == 1
        let selectedPool = usePatternB ? patternBPool : patternAPool
        let picked = rng.pick(from: selectedPool) ?? CandidateParameters(
            pattern: .seriesPlusParallel,
            r1: 4,
            r2: 6,
            r3: 3,
            intermediate: 2,
            req: 6,
            sourceVoltage: 18
        )

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            parameters: picked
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
                    message: "Unable to validate Floor 08 stage specification.",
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

        let r1 = resistorValue(resistor1ID, in: instance.baseGraph) ?? 4.0
        let r2 = resistorValue(resistor2ID, in: instance.baseGraph) ?? 6.0
        let r3 = resistorValue(resistor3ID, in: instance.baseGraph) ?? 3.0
        let allSeriesSum = r1 + r2 + r3
        let seriesTolerance = max(0.05, 0.015 * allSeriesSum)

        let diagnosticMessage: String
        if parsedValue <= 0.0 {
            diagnosticMessage = "Equivalent resistance must be positive."
        } else if abs(parsedValue - allSeriesSum) <= seriesTolerance {
            diagnosticMessage = "You added all three resistors in series; reduce the parallel branch first."
        } else {
            diagnosticMessage = "Recheck the order in which you combined the parallel and series sections."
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
        parameters: CandidateParameters
    ) -> ChallengeInstance {
        let reqDouble = Double(parameters.req)
        let totalCurrent = Double(parameters.sourceVoltage) / reqDouble

        let vsText = "\(parameters.sourceVoltage)"
        let r1Text = "\(parameters.r1)"
        let r2Text = "\(parameters.r2)"
        let r3Text = "\(parameters.r3)"
        let interText = "\(parameters.intermediate)"
        let reqText = "\(parameters.req)"
        let totalCurrentFixed = EngineeringFormatter.fixed(totalCurrent, precision: 2)

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: nInID, label: "nIn"),
            CircuitNode(id: nMidID, label: "nMid")
        ]

        let components: [CircuitComponent]
        let presentation: CircuitPresentation
        let tier3Hint: String
        let workedSolution: WorkedSolution

        switch parameters.pattern {
        case .seriesPlusParallel:
            components = [
                CircuitComponent(
                    id: sourceID,
                    label: "Vs",
                    positiveTerminal: nInID,
                    negativeTerminal: .ground,
                    kind: .dcVoltageSource(volts: Double(parameters.sourceVoltage)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor1ID,
                    label: "R₁",
                    positiveTerminal: nInID,
                    negativeTerminal: nMidID,
                    kind: .resistor(ohms: Double(parameters.r1)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor2ID,
                    label: "R₂",
                    positiveTerminal: nMidID,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: Double(parameters.r2)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor3ID,
                    label: "R₃",
                    positiveTerminal: nMidID,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: Double(parameters.r3)),
                    faultState: .nominal,
                    interactionRole: .fixed
                )
            ]

            presentation = CircuitPresentation(
                nodePositions: [
                    nInID: SchematicPoint(x: 0.12, y: 0.22),
                    nMidID: SchematicPoint(x: 0.46, y: 0.22),
                    .ground: SchematicPoint(x: 0.46, y: 0.78)
                ],
                wireSegments: [
                    WireSegment(
                        id: "wire-vs-to-r1",
                        points: [
                            SchematicPoint(x: 0.12, y: 0.36),
                            SchematicPoint(x: 0.12, y: 0.22),
                            SchematicPoint(x: 0.20, y: 0.22)
                        ],
                        associatedComponentID: resistor1ID
                    ),
                    WireSegment(
                        id: "wire-r1-to-parallel",
                        points: [
                            SchematicPoint(x: 0.38, y: 0.22),
                            SchematicPoint(x: 0.83, y: 0.22),
                            SchematicPoint(x: 0.83, y: 0.35)
                        ],
                        associatedComponentID: resistor3ID
                    ),
                    WireSegment(
                        id: "wire-r2-top",
                        points: [
                            SchematicPoint(x: 0.46, y: 0.22),
                            SchematicPoint(x: 0.46, y: 0.35)
                        ],
                        associatedComponentID: resistor2ID
                    ),
                    WireSegment(
                        id: "wire-r2-bottom",
                        points: [
                            SchematicPoint(x: 0.46, y: 0.65),
                            SchematicPoint(x: 0.46, y: 0.78)
                        ],
                        associatedComponentID: resistor2ID
                    ),
                    WireSegment(
                        id: "wire-bottom-rail",
                        points: [
                            SchematicPoint(x: 0.83, y: 0.65),
                            SchematicPoint(x: 0.83, y: 0.78),
                            SchematicPoint(x: 0.12, y: 0.78),
                            SchematicPoint(x: 0.12, y: 0.64)
                        ],
                        associatedComponentID: resistor3ID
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
                        center: SchematicPoint(x: 0.29, y: 0.22),
                        span: 0.18,
                        orientation: .horizontal,
                        labelAnchor: .top
                    ),
                    resistor2ID: ComponentLayout(
                        center: SchematicPoint(x: 0.46, y: 0.50),
                        span: 0.30,
                        orientation: .vertical,
                        labelAnchor: .right
                    ),
                    resistor3ID: ComponentLayout(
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
                        position: SchematicPoint(x: 0.30, y: 0.48),
                        style: .nodeLabel
                    ),
                    SchematicAnnotation(
                        id: "req-badge",
                        text: "?",
                        position: SchematicPoint(x: 0.30, y: 0.59),
                        style: .targetBadge
                    )
                ]
            )

            tier3Hint = "First reduce (R₂ ∥ R₃), then combine that intermediate value with R₁ in series."

            workedSolution = WorkedSolution(
                formula: "R_eq = R₁ + (R₂ ∥ R₃)",
                substitution: "R₂₃ = (\(r2Text)·\(r3Text))/(\(r2Text)+\(r3Text)) = \(interText) Ω, R_eq = \(r1Text) + \(interText) = \(reqText) Ω",
                resultWithUnits: "\(reqText) Ω",
                meaning: "Combining parallel branches first reveals the effective load seen by the source.",
                detailedSteps: [
                    "Reduce the parallel pair R₂ and R₃: R₂₃ = (\(r2Text) · \(r3Text)) / (\(r2Text) + \(r3Text)) = \(interText) Ω.",
                    "Add series resistor R₁: R_eq = \(r1Text) Ω + \(interText) Ω = \(reqText) Ω.",
                    "Total source current: I_total = \(vsText) V / \(reqText) Ω = \(totalCurrentFixed) A."
                ]
            )

        case .seriesInParallelWithBranch:
            components = [
                CircuitComponent(
                    id: sourceID,
                    label: "Vs",
                    positiveTerminal: nInID,
                    negativeTerminal: .ground,
                    kind: .dcVoltageSource(volts: Double(parameters.sourceVoltage)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor1ID,
                    label: "R₁",
                    positiveTerminal: nInID,
                    negativeTerminal: nMidID,
                    kind: .resistor(ohms: Double(parameters.r1)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor2ID,
                    label: "R₂",
                    positiveTerminal: nMidID,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: Double(parameters.r2)),
                    faultState: .nominal,
                    interactionRole: .fixed
                ),
                CircuitComponent(
                    id: resistor3ID,
                    label: "R₃",
                    positiveTerminal: nInID,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: Double(parameters.r3)),
                    faultState: .nominal,
                    interactionRole: .fixed
                )
            ]

            presentation = CircuitPresentation(
                nodePositions: [
                    nInID: SchematicPoint(x: 0.52, y: 0.22),
                    nMidID: SchematicPoint(x: 0.82, y: 0.22),
                    .ground: SchematicPoint(x: 0.52, y: 0.78)
                ],
                wireSegments: [
                    WireSegment(
                        id: "wire-vs-to-r1",
                        points: [
                            SchematicPoint(x: 0.16, y: 0.36),
                            SchematicPoint(x: 0.16, y: 0.22),
                            SchematicPoint(x: 0.57, y: 0.22)
                        ],
                        associatedComponentID: resistor3ID
                    ),
                    WireSegment(
                        id: "wire-r1-to-r2",
                        points: [
                            SchematicPoint(x: 0.77, y: 0.22),
                            SchematicPoint(x: 0.82, y: 0.22),
                            SchematicPoint(x: 0.82, y: 0.35)
                        ],
                        associatedComponentID: resistor1ID
                    ),
                    WireSegment(
                        id: "wire-r3-top",
                        points: [
                            SchematicPoint(x: 0.52, y: 0.22),
                            SchematicPoint(x: 0.52, y: 0.35)
                        ],
                        associatedComponentID: resistor3ID
                    ),
                    WireSegment(
                        id: "wire-r3-bottom",
                        points: [
                            SchematicPoint(x: 0.52, y: 0.65),
                            SchematicPoint(x: 0.52, y: 0.78)
                        ],
                        associatedComponentID: resistor3ID
                    ),
                    WireSegment(
                        id: "wire-bottom-rail",
                        points: [
                            SchematicPoint(x: 0.82, y: 0.65),
                            SchematicPoint(x: 0.82, y: 0.78),
                            SchematicPoint(x: 0.16, y: 0.78),
                            SchematicPoint(x: 0.16, y: 0.64)
                        ],
                        associatedComponentID: resistor2ID
                    )
                ],
                componentLayouts: [
                    sourceID: ComponentLayout(
                        center: SchematicPoint(x: 0.16, y: 0.50),
                        span: 0.28,
                        orientation: .vertical,
                        labelAnchor: .left,
                        showPolarityMarkers: true
                    ),
                    resistor3ID: ComponentLayout(
                        center: SchematicPoint(x: 0.52, y: 0.50),
                        span: 0.30,
                        orientation: .vertical,
                        labelAnchor: .left
                    ),
                    resistor1ID: ComponentLayout(
                        center: SchematicPoint(x: 0.67, y: 0.22),
                        span: 0.20,
                        orientation: .horizontal,
                        labelAnchor: .top
                    ),
                    resistor2ID: ComponentLayout(
                        center: SchematicPoint(x: 0.82, y: 0.50),
                        span: 0.30,
                        orientation: .vertical,
                        labelAnchor: .right
                    )
                ],
                junctionPoints: [
                    SchematicPoint(x: 0.52, y: 0.22),
                    SchematicPoint(x: 0.52, y: 0.78)
                ],
                annotations: [
                    SchematicAnnotation(
                        id: "req-label",
                        text: "R_eq",
                        position: SchematicPoint(x: 0.67, y: 0.45),
                        style: .nodeLabel
                    ),
                    SchematicAnnotation(
                        id: "req-badge",
                        text: "?",
                        position: SchematicPoint(x: 0.67, y: 0.56),
                        style: .targetBadge
                    )
                ]
            )

            tier3Hint = "First reduce (R₁ + R₂), then combine that intermediate value with R₃ in parallel."

            workedSolution = WorkedSolution(
                formula: "R_eq = (R₁ + R₂) ∥ R₃",
                substitution: "R₁₂ = \(r1Text) + \(r2Text) = \(interText) Ω, R_eq = (\(interText)·\(r3Text))/(\(interText)+\(r3Text)) = \(reqText) Ω",
                resultWithUnits: "\(reqText) Ω",
                meaning: "Reducing series branches first reveals the parallel paths across the source.",
                detailedSteps: [
                    "Add series resistors R₁ and R₂: R₁₂ = \(r1Text) Ω + \(r2Text) Ω = \(interText) Ω.",
                    "Combine R₁₂ in parallel with R₃: R_eq = (\(interText) · \(r3Text)) / (\(interText) + \(r3Text)) = \(reqText) Ω.",
                    "Total source current: I_total = \(vsText) V / \(reqText) Ω = \(totalCurrentFixed) A."
                ]
            )
        }

        let probes = [
            CircuitProbe(
                id: reqProbeID,
                label: "R_eq",
                unit: .ohm,
                kind: .equivalentResistance(nodeA: nInID, nodeB: .ground),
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

        let baseGraph = CircuitGraph(
            id: "floor-08-\(seed)",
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
                body: "Reduce the network from the inside out: collapse the tightest sub-group before combining with the rest."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Identify which resistors share both nodes (parallel) versus share a single unbranched path (series)."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: tier3Hint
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
            title: "MIXED CIRCUITS",
            objectiveText: "Reduce the mixed network to find total equivalent resistance.",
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

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "MIXED CIRCUITS",
            topicTitle: "Mixed Circuits",
            mode: .analysis,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
