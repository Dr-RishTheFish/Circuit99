import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 02: Series Circuits.
public enum Floor02SeriesCircuits {
    public static let floorID = 2
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1002
    public static let defaultSeededReplaySeed: UInt64 = 2002

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let resistor1ID = ComponentID(rawValue: "R1")
    public static let resistor2ID = ComponentID(rawValue: "R2")
    public static let node1ID = NodeID(rawValue: "n1")
    public static let node2ID = NodeID(rawValue: "n2")
    public static let reqProbeID = "R_eq"
    public static let currentProbeID = "I_loop"

    private static let voltageOptions = [9, 12, 18, 24]

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                sourceVoltage: 12,
                r1: 4.0,
                r2: 8.0
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let useHalfSteps = rng.nextIndex(upperBound: 5) == 0 // 20% occasional .5 steps

        let candidates: [Double]
        if useHalfSteps {
            candidates = (2...29).map { Double($0) + 0.5 }
        } else {
            candidates = (2...30).map { Double($0) }
        }

        let r1 = rng.pick(from: candidates) ?? 4.0
        let remaining = candidates.filter { abs($0 - r1) > 0.25 }
        let r2 = rng.pick(from: remaining) ?? 8.0
        let vs = rng.pick(from: voltageOptions) ?? 12

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            sourceVoltage: vs,
            r1: r1,
            r2: r2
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
                    message: "Unable to validate Floor 02 stage specification.",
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
        let r2 = resistorValue(resistor2ID, in: instance.baseGraph) ?? 8.0
        let parallelCombination = (r1 * r2) / (r1 + r2)
        let parallelTolerance = max(0.05, 0.015 * parallelCombination)

        let diagnosticMessage: String
        if parsedValue <= 0.0 {
            diagnosticMessage = "Equivalent resistance of passive resistors must be greater than zero."
        } else if abs(parsedValue - parallelCombination) <= parallelTolerance {
            diagnosticMessage = "That matches a parallel combination rather than a single series path."
        } else if parsedValue < max(r1, r2) - 1e-6 {
            diagnosticMessage = "Series resistance cannot be smaller than any individual resistor in the loop."
        } else {
            diagnosticMessage = "Your entry does not match the combined opposition along the series loop."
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
        r1: Double,
        r2: Double
    ) -> ChallengeInstance {
        let req = r1 + r2
        let loopCurrent = Double(sourceVoltage) / req

        let vsText = "\(sourceVoltage)"
        let r1Text = EngineeringFormatter.compact(r1)
        let r2Text = EngineeringFormatter.compact(r2)
        let reqText = EngineeringFormatter.compact(req)
        let currentFixedText = EngineeringFormatter.fixed(loopCurrent, precision: 2)

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: node1ID, label: "n1"),
            CircuitNode(id: node2ID, label: "n2")
        ]

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: node1ID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: Double(sourceVoltage)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: resistor1ID,
                label: "R₁",
                positiveTerminal: node1ID,
                negativeTerminal: node2ID,
                kind: .resistor(ohms: r1),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: resistor2ID,
                label: "R₂",
                positiveTerminal: node2ID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: r2),
                faultState: .nominal,
                interactionRole: .fixed
            )
        ]

        let probes = [
            CircuitProbe(
                id: reqProbeID,
                label: "R_eq",
                unit: .ohm,
                kind: .equivalentResistance(nodeA: node1ID, nodeB: .ground),
                displayPrecision: 2,
                showLiveInPreview: false
            ),
            CircuitProbe(
                id: currentProbeID,
                label: "I",
                unit: .ampere,
                kind: .componentCurrent(componentID: resistor1ID),
                displayPrecision: 2,
                showLiveInPreview: false
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                node1ID: SchematicPoint(x: 0.20, y: 0.24),
                node2ID: SchematicPoint(x: 0.80, y: 0.24),
                .ground: SchematicPoint(x: 0.50, y: 0.78)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-vs-to-r1",
                    points: [
                        SchematicPoint(x: 0.20, y: 0.38),
                        SchematicPoint(x: 0.20, y: 0.24),
                        SchematicPoint(x: 0.36, y: 0.24)
                    ],
                    associatedComponentID: resistor1ID
                ),
                WireSegment(
                    id: "wire-r1-to-r2",
                    points: [
                        SchematicPoint(x: 0.64, y: 0.24),
                        SchematicPoint(x: 0.80, y: 0.24),
                        SchematicPoint(x: 0.80, y: 0.37)
                    ],
                    associatedComponentID: resistor1ID
                ),
                WireSegment(
                    id: "wire-r2-to-gnd",
                    points: [
                        SchematicPoint(x: 0.80, y: 0.65),
                        SchematicPoint(x: 0.80, y: 0.78),
                        SchematicPoint(x: 0.20, y: 0.78),
                        SchematicPoint(x: 0.20, y: 0.64)
                    ],
                    associatedComponentID: resistor2ID
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.20, y: 0.51),
                    span: 0.26,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true
                ),
                resistor1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.50, y: 0.24),
                    span: 0.28,
                    orientation: .horizontal,
                    labelAnchor: .top
                ),
                resistor2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.80, y: 0.51),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .right
                )
            ],
            junctionPoints: [],
            annotations: [
                SchematicAnnotation(
                    id: "req-label",
                    text: "R_eq",
                    position: SchematicPoint(x: 0.50, y: 0.45),
                    style: .nodeLabel
                ),
                SchematicAnnotation(
                    id: "req-badge",
                    text: "?",
                    position: SchematicPoint(x: 0.50, y: 0.56),
                    style: .targetBadge
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-02-\(seed)",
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
                body: "The same current must pass sequentially through every resistor, so their oppositions add."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "In series, equivalent resistance equals the sum of individual resistances: R_eq = R₁ + R₂."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Sum the two loop resistors directly: R_eq = \(r1Text) Ω + \(r2Text) Ω."
            )
        ]

        let validationPolicy = AnswerValidationPolicy.numericalAnswer(
            NumericalValidationSpec(
                expectedValue: req,
                unit: .ohm,
                displayPrecision: 2,
                roundingPolicy: .exactOrTerminating,
                tolerance: ToleranceSpec(absolute: 0.005, relative: 0.005)
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "SERIES CIRCUITS",
            objectiveText: "Calculate the total equivalent resistance between the source terminals.",
            primaryButtonTitle: "VERIFY",
            editableComponentIDs: [],
            lockedComponentIDs: [],
            usesNumericKeypad: true,
            keypadUnit: .ohm,
            keypadAllowsSign: false,
            hiddenProbeIDs: [reqProbeID, currentProbeID],
            liveReadoutProbeIDs: [],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = WorkedSolution(
            formula: "R_eq = R₁ + R₂",
            substitution: "R_eq = \(r1Text) Ω + \(r2Text) Ω = \(reqText) Ω (I = \(currentFixedText) A)",
            resultWithUnits: "\(reqText) Ω",
            meaning: "Series resistances add directly because current has only one path.",
            detailedSteps: [
                "Follow the single closed loop from the positive source terminal through R₁ and R₂ to ground.",
                "Add the series resistances: R_eq = \(r1Text) Ω + \(r2Text) Ω = \(reqText) Ω.",
                "Resulting loop current: I = \(vsText) V / \(reqText) Ω = \(currentFixedText) A."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "SERIES CIRCUITS",
            topicTitle: "Series Circuits",
            mode: .analysis,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
