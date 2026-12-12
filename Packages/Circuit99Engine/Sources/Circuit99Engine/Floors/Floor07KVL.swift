import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 07: Kirchhoff's Voltage Law (KVL).
public enum Floor07KVL {
    public static let floorID = 7
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1007
    public static let defaultSeededReplaySeed: UInt64 = 2007

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let resistor1ID = ComponentID(rawValue: "R1")
    public static let resistor2ID = ComponentID(rawValue: "R2")
    public static let unknownResistorID = ComponentID(rawValue: "R3")

    public static let node1ID = NodeID(rawValue: "n1")
    public static let node2ID = NodeID(rawValue: "n2")
    public static let node3ID = NodeID(rawValue: "n3")
    public static let unknownVoltageProbeID = "V_x"

    private static let tolerance = ToleranceSpec(absolute: 0.005, relative: 0.005)

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                loopCurrent: 1.0,
                v1Drop: 5,
                v2Drop: 3,
                v3DropMagnitude: 4,
                isUnknownPolarityFlipped: false
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)

        let loopCurrent = rng.nextInt(in: 0...1) == 0 ? 1.0 : 2.0
        let v1Drop = rng.nextInt(in: 2...12)
        let v2Drop = rng.nextInt(in: 2...12)
        let minV3 = max(2, 10 - v1Drop - v2Drop)
        let maxV3 = min(12, 36 - v1Drop - v2Drop)
        let v3DropMagnitude = rng.nextInt(in: minV3...maxV3)
        let isUnknownPolarityFlipped = rng.nextInt(in: 1...100) <= 35

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            loopCurrent: loopCurrent,
            v1Drop: v1Drop,
            v2Drop: v2Drop,
            v3DropMagnitude: v3DropMagnitude,
            isUnknownPolarityFlipped: isUnknownPolarityFlipped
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
                    message: "Unable to validate Floor 07 stage specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let parsedValue: Double
        switch DCChallengeEngine.validateNumericalInput(workingState.numericalInput, spec: spec) {
        case .feedback(let formatFeedback):
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: formatFeedback
            )
        case .parsed(let value):
            parsedValue = value
        }

        let solveResult = solver.solve(instance.baseGraph)
        guard case .solved(let solution) = solveResult else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(
                    message: "The closed loop could not be solved in its current configuration.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }

        if DCChallengeEngine.matchesNumericalSpec(parsedValue, spec: spec) {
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

        let diagnosticMessage: String
        if abs(spec.expectedValue) > 1e-9,
           spec.tolerance.matches(actual: parsedValue, expected: -spec.expectedValue) {
            diagnosticMessage = "Magnitude matches, but check the marked + and − polarity terminals on V_x."
        } else {
            diagnosticMessage = "The signed voltage drops around the closed loop do not sum to zero."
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
        if let stage = instance.stages.first,
           case .numericalAnswer(let spec) = stage.validationPolicy {
            next.numericalInput = EngineeringFormatter.compact(spec.expectedValue)
        }
        return next
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        loopCurrent: Double,
        v1Drop: Int,
        v2Drop: Int,
        v3DropMagnitude: Int,
        isUnknownPolarityFlipped: Bool
    ) -> ChallengeInstance {
        let sourceVolts = v1Drop + v2Drop + v3DropMagnitude
        let r1Ohms = Double(v1Drop) / loopCurrent
        let r2Ohms = Double(v2Drop) / loopCurrent
        let r3Ohms = Double(v3DropMagnitude) / loopCurrent

        let expectedVx = isUnknownPolarityFlipped
            ? -Double(v3DropMagnitude)
            : Double(v3DropMagnitude)

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: node1ID, label: "n1"),
            CircuitNode(id: node2ID, label: "n2"),
            CircuitNode(id: node3ID, label: "n3")
        ]

        let r3PositiveTerminal: NodeID = isUnknownPolarityFlipped ? .ground : node3ID
        let r3NegativeTerminal: NodeID = isUnknownPolarityFlipped ? node3ID : .ground

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: node1ID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: Double(sourceVolts))
            ),
            CircuitComponent(
                id: resistor1ID,
                label: "V₁ = \(v1Drop) V",
                positiveTerminal: node1ID,
                negativeTerminal: node2ID,
                kind: .resistor(ohms: r1Ohms)
            ),
            CircuitComponent(
                id: resistor2ID,
                label: "V₂ = \(v2Drop) V",
                positiveTerminal: node2ID,
                negativeTerminal: node3ID,
                kind: .resistor(ohms: r2Ohms)
            ),
            CircuitComponent(
                id: unknownResistorID,
                label: "V_x",
                positiveTerminal: r3PositiveTerminal,
                negativeTerminal: r3NegativeTerminal,
                kind: .resistor(ohms: r3Ohms)
            )
        ]

        let probes = [
            CircuitProbe(
                id: unknownVoltageProbeID,
                label: "V_x",
                unit: .volt,
                kind: .componentVoltageDrop(componentID: unknownResistorID),
                displayPrecision: 2,
                showLiveInPreview: false
            )
        ]

        let vxRightStyle: AnnotationStyle = isUnknownPolarityFlipped ? .polarityMinus : .polarityPlus
        let vxRightText = isUnknownPolarityFlipped ? "−" : "+"
        let vxLeftStyle: AnnotationStyle = isUnknownPolarityFlipped ? .polarityPlus : .polarityMinus
        let vxLeftText = isUnknownPolarityFlipped ? "+" : "−"

        let presentation = CircuitPresentation(
            nodePositions: [
                .ground: SchematicPoint(x: 0.25, y: 0.78),
                node1ID: SchematicPoint(x: 0.25, y: 0.22),
                node2ID: SchematicPoint(x: 0.87, y: 0.22),
                node3ID: SchematicPoint(x: 0.87, y: 0.78)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-left",
                    points: [SchematicPoint(x: 0.25, y: 0.78), SchematicPoint(x: 0.25, y: 0.22)],
                    associatedComponentID: sourceID
                ),
                WireSegment(
                    id: "wire-top",
                    points: [SchematicPoint(x: 0.25, y: 0.22), SchematicPoint(x: 0.87, y: 0.22)],
                    associatedComponentID: resistor1ID
                ),
                WireSegment(
                    id: "wire-right",
                    points: [SchematicPoint(x: 0.87, y: 0.22), SchematicPoint(x: 0.87, y: 0.78)],
                    associatedComponentID: resistor2ID
                ),
                WireSegment(
                    id: "wire-bottom",
                    points: [SchematicPoint(x: 0.87, y: 0.78), SchematicPoint(x: 0.25, y: 0.78)],
                    associatedComponentID: unknownResistorID
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.25, y: 0.50),
                    span: 0.30,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true,
                    displayValueOverride: "V_s = \(sourceVolts) V"
                ),
                resistor1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.56, y: 0.22),
                    span: 0.28,
                    orientation: .horizontal,
                    labelAnchor: .top,
                    hideNominalValue: true,
                    displayValueOverride: "V₁ = \(v1Drop) V"
                ),
                resistor2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.87, y: 0.50),
                    span: 0.30,
                    orientation: .vertical,
                    labelAnchor: .right,
                    hideNominalValue: true,
                    displayValueOverride: "V₂ = \(v2Drop) V"
                ),
                unknownResistorID: ComponentLayout(
                    center: SchematicPoint(x: 0.56, y: 0.78),
                    span: 0.28,
                    orientation: .horizontal,
                    labelAnchor: .bottom,
                    showUnknownBadge: true,
                    hideNominalValue: true,
                    displayValueOverride: "V_x = ?"
                )
            ],
            junctionPoints: [],
            annotations: [
                // R1 (+ on left n1 side, − on right n2 side)
                SchematicAnnotation(
                    id: "pol-r1-plus",
                    text: "+",
                    position: SchematicPoint(x: 0.39, y: 0.30),
                    style: .polarityPlus
                ),
                SchematicAnnotation(
                    id: "pol-r1-minus",
                    text: "−",
                    position: SchematicPoint(x: 0.73, y: 0.30),
                    style: .polarityMinus
                ),
                // R2 (+ on top n2 side, − on bottom n3 side)
                SchematicAnnotation(
                    id: "pol-r2-plus",
                    text: "+",
                    position: SchematicPoint(x: 0.79, y: 0.33),
                    style: .polarityPlus
                ),
                SchematicAnnotation(
                    id: "pol-r2-minus",
                    text: "−",
                    position: SchematicPoint(x: 0.79, y: 0.67),
                    style: .polarityMinus
                ),
                // V_x (right side is n3, left side is gnd)
                SchematicAnnotation(
                    id: "pol-vx-right",
                    text: vxRightText,
                    position: SchematicPoint(x: 0.73, y: 0.70),
                    style: vxRightStyle
                ),
                SchematicAnnotation(
                    id: "pol-vx-left",
                    text: vxLeftText,
                    position: SchematicPoint(x: 0.39, y: 0.70),
                    style: vxLeftStyle
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-07-\(seed)",
            groundNode: .ground,
            nodes: nodes,
            components: components,
            probes: probes,
            presentation: presentation
        )

        let vxPolarityPhrase = isUnknownPolarityFlipped
            ? "the reversed −/+ marks on V_x"
            : "the +/− marks on V_x"

        let hints = [
            HintTier(
                tier: 1,
                title: "INTUITION",
                body: "Following a complete closed loop brings you back to your starting electric potential."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Kirchhoff's Voltage Law states that the signed sum of rises and drops around a loop equals zero: ∑ ΔV = 0."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Trace clockwise: +\(sourceVolts) V rise minus \(v1Drop) V minus \(v2Drop) V, accounting for \(vxPolarityPhrase)."
            )
        ]

        let validationSpec = NumericalValidationSpec(
            expectedValue: expectedVx,
            unit: .volt,
            displayPrecision: 2,
            roundingPolicy: .exactOrTerminating,
            tolerance: tolerance
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "KIRCHHOFF'S VOLTAGE LAW",
            objectiveText: "Find the voltage drop V_x across the lower branch.",
            primaryButtonTitle: "VERIFY",
            editableComponentIDs: [],
            lockedComponentIDs: [],
            usesNumericKeypad: true,
            keypadUnit: .volt,
            keypadAllowsSign: true,
            hiddenProbeIDs: [unknownVoltageProbeID],
            liveReadoutProbeIDs: [],
            validationPolicy: .numericalAnswer(validationSpec),
            hints: hints
        )

        let vxText = EngineeringFormatter.compact(expectedVx)
        let loopSignOnVx = isUnknownPolarityFlipped ? "+" : "−"
        let substitution = "+\(sourceVolts) V − \(v1Drop) V − \(v2Drop) V \(loopSignOnVx) V_x = 0 ⇒ V_x = \(vxText) V"
        let meaning = isUnknownPolarityFlipped
            ? "Loop rises equal loop drops around every closed path; the negative sign reflects the reversed +/− probe polarity."
            : "Loop rises equal loop drops around every closed path."

        let step3 = isUnknownPolarityFlipped
            ? "Crossing from − to + on the reversed lower branch adds +V_x: +\(sourceVolts) − \(v1Drop) − \(v2Drop) + V_x = 0 ⇒ V_x = \(vxText) V."
            : "Crossing from + to − on the lower branch subtracts V_x: +\(sourceVolts) − \(v1Drop) − \(v2Drop) − V_x = 0 ⇒ V_x = \(vxText) V."

        let workedSolution = WorkedSolution(
            formula: "∑ ΔV = 0",
            substitution: substitution,
            resultWithUnits: "\(vxText) V",
            meaning: meaning,
            detailedSteps: [
                "Start at ground and trace clockwise across the source (a +\(sourceVolts) V potential rise).",
                "Subtract the drops across the upper and right branches: −\(v1Drop) V and −\(v2Drop) V.",
                step3
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "KIRCHHOFF'S VOLTAGE LAW",
            topicTitle: "Kirchhoff's Voltage Law",
            mode: .analysis,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
