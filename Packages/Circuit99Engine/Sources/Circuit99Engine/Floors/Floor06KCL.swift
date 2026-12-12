import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 06: Kirchhoff's Current Law (KCL).
public enum Floor06KCL {
    public static let floorID = 6
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 1006
    public static let defaultSeededReplaySeed: UInt64 = 2006

    public static let junctionNodeID = NodeID(rawValue: "nJ")
    public static let senseResistorID = ComponentID(rawValue: "R_sense")
    public static let currentProbeID = "I_missing"

    private enum ArrowSense: Equatable, Sendable {
        case intoJunction
        case outOfJunction
    }

    private enum SpokeSlot: Sendable {
        case left
        case right
        case top
        case bottom
    }

    private struct KnownBranchSpec: Sendable {
        let componentID: ComponentID
        let groundStubNodeID: NodeID
        let wireID: ComponentID
        let labelSymbol: String
        let magnitudeAmperes: Double
        let arrowSense: ArrowSense
        let slot: SpokeSlot
    }

    private static let tolerance = ToleranceSpec(absolute: 0.005, relative: 0.005)
    private static let nonZeroMagnitudes: [Double] = stride(from: 0.5, through: 9.0, by: 0.5).map { $0 }

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            let branches = [
                KnownBranchSpec(
                    componentID: ComponentID(rawValue: "Is1"),
                    groundStubNodeID: NodeID(rawValue: "nG1"),
                    wireID: ComponentID(rawValue: "W_gnd1"),
                    labelSymbol: "I₁",
                    magnitudeAmperes: 5.0,
                    arrowSense: .intoJunction,
                    slot: .left
                ),
                KnownBranchSpec(
                    componentID: ComponentID(rawValue: "Is2"),
                    groundStubNodeID: NodeID(rawValue: "nG2"),
                    wireID: ComponentID(rawValue: "W_gnd2"),
                    labelSymbol: "I₂",
                    magnitudeAmperes: 8.0,
                    arrowSense: .outOfJunction,
                    slot: .right
                )
            ]
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                knownBranches: branches,
                unknownLabelSymbol: "I₃",
                unknownArrowSense: .outOfJunction
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let branchCount = rng.nextInt(in: 3...4)
        let knownCount = branchCount - 1
        let forceZeroTarget = rng.nextInt(in: 1...10) == 1

        var signedInflows: [Double] = []
        if forceZeroTarget {
            signedInflows = generateBalancedInflows(count: knownCount, rng: &rng)
        }

        if signedInflows.isEmpty {
            for _ in 0..<64 {
                var candidate: [Double] = []
                for _ in 0..<knownCount {
                    let mag = rng.pick(from: nonZeroMagnitudes) ?? 2.0
                    let sign = rng.nextInt(in: 0...1) == 0 ? 1.0 : -1.0
                    candidate.append(sign * mag)
                }
                let netInto = candidate.reduce(0.0, +)
                if abs(netInto) <= 12.0 {
                    signedInflows = candidate
                    break
                }
            }
        }

        if signedInflows.isEmpty {
            signedInflows = knownCount == 2 ? [4.0, -6.5] : [5.0, -7.0, -2.5]
        }

        let slots: [SpokeSlot] = knownCount == 2 ? [.left, .right] : [.left, .right, .top]
        let subscripts = ["₁", "₂", "₃", "₄"]
        let branches: [KnownBranchSpec] = signedInflows.enumerated().map { index, signedIn in
            let sub = subscripts[index]
            let sense: ArrowSense = signedIn >= 0 ? .intoJunction : .outOfJunction
            return KnownBranchSpec(
                componentID: ComponentID(rawValue: "Is\(index + 1)"),
                groundStubNodeID: NodeID(rawValue: "nG\(index + 1)"),
                wireID: ComponentID(rawValue: "W_gnd\(index + 1)"),
                labelSymbol: "I\(sub)",
                magnitudeAmperes: abs(signedIn),
                arrowSense: sense,
                slot: slots[index]
            )
        }

        let unknownSub = subscripts[knownCount]
        let unknownSense: ArrowSense = rng.nextInt(in: 0...1) == 0 ? .outOfJunction : .intoJunction

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            knownBranches: branches,
            unknownLabelSymbol: "I\(unknownSub)",
            unknownArrowSense: unknownSense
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
                    message: "Unable to validate Floor 06 stage specification.",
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
                    message: "The junction circuit could not be solved in its current configuration.",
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
            diagnosticMessage = "Magnitude matches, but check the arrow direction — your sign reverses the flow."
        } else {
            diagnosticMessage = "Your current value leaves the junction unbalanced (entering and leaving currents do not sum equally)."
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

    private static func generateBalancedInflows(
        count: Int,
        rng: inout SeededGenerator
    ) -> [Double] {
        for _ in 0..<48 {
            if count == 2 {
                let mag = rng.pick(from: nonZeroMagnitudes) ?? 4.0
                return rng.nextInt(in: 0...1) == 0 ? [mag, -mag] : [-mag, mag]
            } else {
                let m1 = (rng.nextInt(in: 0...1) == 0 ? 1.0 : -1.0) * (rng.pick(from: nonZeroMagnitudes) ?? 3.0)
                let m2 = (rng.nextInt(in: 0...1) == 0 ? 1.0 : -1.0) * (rng.pick(from: nonZeroMagnitudes) ?? 2.0)
                let m3 = -(m1 + m2)
                if abs(m3) >= 0.5 && abs(m3) <= 9.0 {
                    return [m1, m2, m3]
                }
            }
        }
        return []
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        knownBranches: [KnownBranchSpec],
        unknownLabelSymbol: String,
        unknownArrowSense: ArrowSense
    ) -> ChallengeInstance {
        var nodes: [CircuitNode] = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: junctionNodeID, label: "nJ")
        ]
        var nodePositions: [NodeID: SchematicPoint] = [
            junctionNodeID: SchematicPoint(x: 0.50, y: 0.50),
            .ground: SchematicPoint(x: 0.50, y: 0.88)
        ]

        var components: [CircuitComponent] = []
        var componentLayouts: [ComponentID: ComponentLayout] = [:]
        var wireSegments: [WireSegment] = []

        var netIntoJunction = 0.0
        var incomingTerms: [String] = []
        var outgoingTerms: [String] = []

        for branch in knownBranches {
            nodes.append(CircuitNode(id: branch.groundStubNodeID, label: branch.groundStubNodeID.rawValue))

            let stubPoint: SchematicPoint
            let center: SchematicPoint
            let orientation: ComponentOrientation
            let labelAnchor: LabelAnchor
            let spokeWirePoints: [SchematicPoint]
            let groundTickPoints: [[SchematicPoint]]

            switch branch.slot {
            case .left:
                stubPoint = SchematicPoint(x: 0.14, y: 0.50)
                center = SchematicPoint(x: 0.32, y: 0.50)
                orientation = .horizontal
                labelAnchor = .bottom
                spokeWirePoints = [stubPoint, SchematicPoint(x: 0.50, y: 0.50)]
                groundTickPoints = [
                    [SchematicPoint(x: 0.14, y: 0.45), SchematicPoint(x: 0.14, y: 0.55)],
                    [SchematicPoint(x: 0.115, y: 0.465), SchematicPoint(x: 0.115, y: 0.535)],
                    [SchematicPoint(x: 0.09, y: 0.48), SchematicPoint(x: 0.09, y: 0.52)]
                ]
            case .right:
                stubPoint = SchematicPoint(x: 0.86, y: 0.50)
                center = SchematicPoint(x: 0.68, y: 0.50)
                orientation = .horizontal
                labelAnchor = .top
                spokeWirePoints = [SchematicPoint(x: 0.50, y: 0.50), stubPoint]
                groundTickPoints = [
                    [SchematicPoint(x: 0.86, y: 0.45), SchematicPoint(x: 0.86, y: 0.55)],
                    [SchematicPoint(x: 0.885, y: 0.465), SchematicPoint(x: 0.885, y: 0.535)],
                    [SchematicPoint(x: 0.91, y: 0.48), SchematicPoint(x: 0.91, y: 0.52)]
                ]
            case .top:
                stubPoint = SchematicPoint(x: 0.50, y: 0.12)
                center = SchematicPoint(x: 0.50, y: 0.30)
                orientation = .vertical
                labelAnchor = .left
                spokeWirePoints = [stubPoint, SchematicPoint(x: 0.50, y: 0.50)]
                groundTickPoints = [
                    [SchematicPoint(x: 0.46, y: 0.12), SchematicPoint(x: 0.54, y: 0.12)],
                    [SchematicPoint(x: 0.475, y: 0.095), SchematicPoint(x: 0.525, y: 0.095)],
                    [SchematicPoint(x: 0.49, y: 0.07), SchematicPoint(x: 0.51, y: 0.07)]
                ]
            case .bottom:
                stubPoint = SchematicPoint(x: 0.50, y: 0.88)
                center = SchematicPoint(x: 0.50, y: 0.70)
                orientation = .vertical
                labelAnchor = .right
                spokeWirePoints = [SchematicPoint(x: 0.50, y: 0.50), stubPoint]
                groundTickPoints = [
                    [SchematicPoint(x: 0.46, y: 0.88), SchematicPoint(x: 0.54, y: 0.88)],
                    [SchematicPoint(x: 0.475, y: 0.905), SchematicPoint(x: 0.525, y: 0.905)],
                    [SchematicPoint(x: 0.49, y: 0.93), SchematicPoint(x: 0.51, y: 0.93)]
                ]
            }

            nodePositions[branch.groundStubNodeID] = stubPoint

            // Connect auxiliary stub node to ground with an ideal wire so `posIsFirst`
            // reflects each spoke's true geometric terminal coordinates on the schematic.
            components.append(
                CircuitComponent(
                    id: branch.wireID,
                    label: "",
                    positiveTerminal: branch.groundStubNodeID,
                    negativeTerminal: .ground,
                    kind: .idealWire
                )
            )

            let posTerminal: NodeID
            let negTerminal: NodeID
            switch branch.arrowSense {
            case .intoJunction:
                posTerminal = branch.groundStubNodeID
                negTerminal = junctionNodeID
                netIntoJunction += branch.magnitudeAmperes
                incomingTerms.append("\(EngineeringFormatter.compact(branch.magnitudeAmperes)) A")
            case .outOfJunction:
                posTerminal = junctionNodeID
                negTerminal = branch.groundStubNodeID
                netIntoJunction -= branch.magnitudeAmperes
                outgoingTerms.append("\(EngineeringFormatter.compact(branch.magnitudeAmperes)) A")
            }

            let magText = EngineeringFormatter.compact(branch.magnitudeAmperes)
            components.append(
                CircuitComponent(
                    id: branch.componentID,
                    label: branch.labelSymbol,
                    positiveTerminal: posTerminal,
                    negativeTerminal: negTerminal,
                    kind: .dcCurrentSource(amperes: branch.magnitudeAmperes)
                )
            )

            componentLayouts[branch.componentID] = ComponentLayout(
                center: center,
                span: 0.24,
                orientation: orientation,
                labelAnchor: labelAnchor,
                showCurrentArrow: true,
                currentArrowDirection: .forward,
                displayValueOverride: "\(branch.labelSymbol) = \(magText) A"
            )

            wireSegments.append(
                WireSegment(
                    id: "wire-\(branch.componentID.rawValue)",
                    points: spokeWirePoints,
                    associatedComponentID: branch.componentID
                )
            )
            for (tickIndex, tickPoints) in groundTickPoints.enumerated() {
                wireSegments.append(
                    WireSegment(
                        id: "wire-\(branch.componentID.rawValue)-gnd-\(tickIndex)",
                        points: tickPoints,
                        associatedComponentID: branch.componentID
                    )
                )
            }
        }

        // Unknown sense resistor (1.0 Ω) on bottom spoke between nJ and .ground.
        let sensePos: NodeID
        let senseNeg: NodeID
        let expectedCurrent: Double
        switch unknownArrowSense {
        case .outOfJunction:
            sensePos = junctionNodeID
            senseNeg = .ground
            expectedCurrent = netIntoJunction == 0.0 ? 0.0 : netIntoJunction
            outgoingTerms.append(unknownLabelSymbol)
        case .intoJunction:
            sensePos = .ground
            senseNeg = junctionNodeID
            expectedCurrent = netIntoJunction == 0.0 ? 0.0 : -netIntoJunction
            incomingTerms.append(unknownLabelSymbol)
        }

        components.append(
            CircuitComponent(
                id: senseResistorID,
                label: unknownLabelSymbol,
                positiveTerminal: sensePos,
                negativeTerminal: senseNeg,
                kind: .resistor(ohms: 1.0)
            )
        )

        componentLayouts[senseResistorID] = ComponentLayout(
            center: SchematicPoint(x: 0.50, y: 0.70),
            span: 0.24,
            orientation: .vertical,
            labelAnchor: .right,
            showCurrentArrow: true,
            currentArrowDirection: .forward,
            showUnknownBadge: true,
            hideNominalValue: true,
            displayValueOverride: "\(unknownLabelSymbol) = ? A"
        )

        wireSegments.append(
            WireSegment(
                id: "wire-\(senseResistorID.rawValue)",
                points: [SchematicPoint(x: 0.50, y: 0.50), SchematicPoint(x: 0.50, y: 0.88)],
                associatedComponentID: senseResistorID
            )
        )
        let bottomGroundTicks: [[SchematicPoint]] = [
            [SchematicPoint(x: 0.46, y: 0.88), SchematicPoint(x: 0.54, y: 0.88)],
            [SchematicPoint(x: 0.475, y: 0.905), SchematicPoint(x: 0.525, y: 0.905)],
            [SchematicPoint(x: 0.49, y: 0.93), SchematicPoint(x: 0.51, y: 0.93)]
        ]
        for (tickIndex, tickPoints) in bottomGroundTicks.enumerated() {
            wireSegments.append(
                WireSegment(
                    id: "wire-\(senseResistorID.rawValue)-gnd-\(tickIndex)",
                    points: tickPoints,
                    associatedComponentID: senseResistorID
                )
            )
        }

        let presentation = CircuitPresentation(
            nodePositions: nodePositions,
            wireSegments: wireSegments,
            componentLayouts: componentLayouts,
            junctionPoints: [SchematicPoint(x: 0.50, y: 0.50)],
            annotations: [
                SchematicAnnotation(
                    id: "label-junction",
                    text: "nJ",
                    position: SchematicPoint(x: 0.56, y: 0.44),
                    style: .nodeLabel
                )
            ]
        )

        let probes = [
            CircuitProbe(
                id: currentProbeID,
                label: unknownLabelSymbol,
                unit: .ampere,
                kind: .componentCurrent(componentID: senseResistorID),
                displayPrecision: 2,
                showLiveInPreview: false
            )
        ]

        let baseGraph = CircuitGraph(
            id: "floor-06-\(seed)",
            groundNode: .ground,
            nodes: nodes,
            components: components,
            probes: probes,
            presentation: presentation
        )

        let inSumExpr = incomingTerms.isEmpty ? "0 A" : incomingTerms.joined(separator: " + ")
        let outSumExpr = outgoingTerms.isEmpty ? "0 A" : outgoingTerms.joined(separator: " + ")
        let expectedText = EngineeringFormatter.compact(expectedCurrent)
        let magText = EngineeringFormatter.compact(abs(expectedCurrent))

        let hints = [
            HintTier(
                tier: 1,
                title: "INTUITION",
                body: "Charge cannot accumulate at a junction: total current entering equals total current leaving."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Sum currents by arrow direction: ∑ I_in = ∑ I_out. Use a minus sign when flow opposes the drawn arrow."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Write the balance: \(inSumExpr) = \(outSumExpr), and solve for the unknown arrow."
            )
        ]

        let validationSpec = NumericalValidationSpec(
            expectedValue: expectedCurrent,
            unit: .ampere,
            displayPrecision: 2,
            roundingPolicy: .exactOrTerminating,
            tolerance: tolerance
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "KIRCHHOFF'S CURRENT LAW",
            objectiveText: "Determine the signed current \(unknownLabelSymbol) at the junction.",
            primaryButtonTitle: "VERIFY",
            editableComponentIDs: [],
            lockedComponentIDs: [],
            usesNumericKeypad: true,
            keypadUnit: .ampere,
            keypadAllowsSign: true,
            hiddenProbeIDs: [currentProbeID],
            liveReadoutProbeIDs: [],
            validationPolicy: .numericalAnswer(validationSpec),
            hints: hints
        )

        let oppositeFlowDirection = unknownArrowSense == .outOfJunction
            ? "into the junction"
            : "out of the junction"
        let alignedFlowDirection = unknownArrowSense == .outOfJunction
            ? "out of the junction"
            : "into the junction"

        let meaning: String
        if expectedCurrent < -1e-9 {
            meaning = "A \(expectedText) A reading indicates \(magText) A actually flows \(oppositeFlowDirection), opposite the drawn arrow."
        } else if expectedCurrent > 1e-9 {
            meaning = "A \(expectedText) A reading confirms \(expectedText) A flows \(alignedFlowDirection), matching the drawn arrow."
        } else {
            meaning = "A 0 A reading means incoming and outgoing currents already balance with zero net flow in \(unknownLabelSymbol)."
        }

        let workedSolution = WorkedSolution(
            formula: "∑ I_in = ∑ I_out",
            substitution: "\(inSumExpr) = \(outSumExpr) ⇒ \(unknownLabelSymbol) = \(expectedText) A",
            resultWithUnits: "\(expectedText) A",
            meaning: meaning,
            detailedSteps: [
                "Group branch currents at junction nJ according to their reference arrows: entering = \(inSumExpr), leaving = \(outSumExpr).",
                "Apply Kirchhoff's Current Law: \(inSumExpr) = \(outSumExpr).",
                "Solve for \(unknownLabelSymbol): \(unknownLabelSymbol) = \(expectedText) A."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "KIRCHHOFF'S CURRENT LAW",
            topicTitle: "Kirchhoff's Current Law",
            mode: .analysis,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
