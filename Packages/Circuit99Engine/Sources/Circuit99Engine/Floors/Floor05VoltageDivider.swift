import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 05: Voltage Divider.
public enum Floor05VoltageDivider {
    public static let floorID = 5
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 5001
    public static let defaultSeededReplaySeed: UInt64 = 5101

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let r1ID = ComponentID(rawValue: "R1")
    public static let r2ID = ComponentID(rawValue: "R2")
    public static let inNodeID = NodeID(rawValue: "nIn")
    public static let outNodeID = NodeID(rawValue: "nOut")
    public static let vOutProbeID = "V_out"

    private struct ResistorPair: Equatable, Sendable {
        let r1: Int
        let r2: Int
    }

    private struct CandidateParameters: Sendable {
        let numerator: Int
        let denominator: Int
        let multiplier: Int
        let sourceVoltage: Int
        let targetVoltage: Int
        let reachablePairs: [ResistorPair]
    }

    private static let minSliderOhms = 2
    private static let maxSliderOhms = 24
    private static let stepSliderOhms = 2

    private static let candidatePool: [CandidateParameters] = {
        let denominators = [3, 4, 5, 6]
        let multipliers = [2, 3, 4, 5]
        var pool: [CandidateParameters] = []

        for d in denominators {
            for n in 1..<d where gcd(n, d) == 1 {
                let pairs = computeReachablePairs(numerator: n, denominator: d)
                guard pairs.count >= 3 else { continue }

                for k in multipliers {
                    let vSource = k * d
                    guard (6...30).contains(vSource) else { continue }
                    let vTarget = k * n
                    pool.append(
                        CandidateParameters(
                            numerator: n,
                            denominator: d,
                            multiplier: k,
                            sourceVoltage: vSource,
                            targetVoltage: vTarget,
                            reachablePairs: pairs
                        )
                    )
                }
            }
        }
        return pool
    }()

    public static func makeChallenge(seed: UInt64?, preferCanonical: Bool) -> ChallengeInstance {
        if preferCanonical {
            let canonicalPairs = computeReachablePairs(numerator: 1, denominator: 3)
            return buildInstance(
                seed: canonicalSeed,
                isCanonical: true,
                difficultyClassification: "Canonical",
                numerator: 1,
                denominator: 3,
                sourceVoltage: 12,
                targetVoltage: 4,
                initialR1: 6,
                initialR2: 6,
                defaultSolutionPair: canonicalPairs.count >= 2 ? canonicalPairs[1] : ResistorPair(r1: 8, r2: 4)
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let fallbackPairs = computeReachablePairs(numerator: 1, denominator: 3)
        let picked = rng.pick(from: candidatePool) ?? CandidateParameters(
            numerator: 1,
            denominator: 3,
            multiplier: 4,
            sourceVoltage: 12,
            targetVoltage: 4,
            reachablePairs: fallbackPairs
        )

        let tolerance = ToleranceSpec(absolute: 0.02, relative: 0.0)
        let initialPair = pickOffTargetInitialPair(
            sourceVoltage: picked.sourceVoltage,
            targetVoltage: picked.targetVoltage,
            tolerance: tolerance,
            rng: &rng
        )
        let defaultSol = picked.reachablePairs.count >= 2 ? picked.reachablePairs[1] : picked.reachablePairs[0]

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            numerator: picked.numerator,
            denominator: picked.denominator,
            sourceVoltage: picked.sourceVoltage,
            targetVoltage: picked.targetVoltage,
            initialR1: initialPair.r1,
            initialR2: initialPair.r2,
            defaultSolutionPair: defaultSol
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
                    message: "The divider path is interrupted; maintain a continuous resistive path to ground.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }

        guard let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let targetCondition = physicalSpec.conditions.first,
              case .nodeVoltage(let nodeID, let targetVolts, let tolerance) = targetCondition
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Floor 05 stage specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let measuredVoltage = solution.nodeVoltages[nodeID] ?? 0.0
        if tolerance.matches(actual: measuredVoltage, expected: targetVolts) {
            let customWorked = buildWorkedSolution(
                in: effectiveGraph,
                measuredVoltage: measuredVoltage,
                targetVoltage: targetVolts
            ) ?? instance.workedSolution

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

        let measuredText = EngineeringFormatter.fixed(measuredVoltage, precision: 2)
        let targetText = EngineeringFormatter.fixed(targetVolts, precision: 2)
        let message: String
        if measuredVoltage < targetVolts {
            message = "V_out reads \(measuredText) V (below \(targetText) V). Increase R₂ or decrease R₁."
        } else {
            message = "V_out reads \(measuredText) V (above \(targetText) V). Decrease R₂ or increase R₁."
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
              let r1Component = instance.baseGraph.component(id: r1ID),
              case .slider(let r1Spec) = r1Component.interactionRole,
              let r2Component = instance.baseGraph.component(id: r2ID),
              case .slider(let r2Spec) = r2Component.interactionRole,
              let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let condition = physicalSpec.conditions.first,
              case .nodeVoltage(_, let targetVolts, let tolerance) = condition,
              volts > 0
        else {
            return next
        }

        let r1Ticks = sliderTicks(for: r1Spec)
        let r2Ticks = sliderTicks(for: r2Spec)
        var validPairs: [(r1: Double, r2: Double)] = []
        var bestFallback: (r1: Double, r2: Double, error: Double)?

        for r1 in r1Ticks {
            for r2 in r2Ticks {
                let vOut = volts * r2 / (r1 + r2)
                let error = abs(vOut - targetVolts)
                if tolerance.matches(actual: vOut, expected: targetVolts) {
                    validPairs.append((r1: r1, r2: r2))
                }
                if bestFallback == nil || error < bestFallback!.error {
                    bestFallback = (r1: r1, r2: r2, error: error)
                }
            }
        }

        validPairs.sort { lhs, rhs in
            let leftSum = lhs.r1 + lhs.r2
            let rightSum = rhs.r1 + rhs.r2
            if abs(leftSum - rightSum) > 1e-9 {
                return leftSum < rightSum
            }
            return lhs.r1 < rhs.r1
        }

        let chosen: (r1: Double, r2: Double)
        if !validPairs.isEmpty {
            chosen = validPairs.count >= 2 ? validPairs[1] : validPairs[0]
        } else if let fallback = bestFallback {
            chosen = (r1: fallback.r1, r2: fallback.r2)
        } else {
            return next
        }

        next.componentOverrides[r1ID] = ComponentOverride(
            kind: .resistor(ohms: chosen.r1),
            faultState: .nominal
        )
        next.componentOverrides[r2ID] = ComponentOverride(
            kind: .resistor(ohms: chosen.r2),
            faultState: .nominal
        )
        return next
    }

    private static func computeReachablePairs(numerator: Int, denominator: Int) -> [ResistorPair] {
        let r1Unit = 2 * (denominator - numerator)
        let r2Unit = 2 * numerator
        var pairs: [ResistorPair] = []
        var m = 1
        while true {
            let r1 = m * r1Unit
            let r2 = m * r2Unit
            if r1 > maxSliderOhms || r2 > maxSliderOhms {
                break
            }
            if r1 >= minSliderOhms && r2 >= minSliderOhms {
                pairs.append(ResistorPair(r1: r1, r2: r2))
            }
            m += 1
        }
        return pairs
    }

    private static func pickOffTargetInitialPair(
        sourceVoltage: Int,
        targetVoltage: Int,
        tolerance: ToleranceSpec,
        rng: inout SeededGenerator
    ) -> ResistorPair {
        let initialCandidates = [4, 6, 8, 10, 12, 14, 16]
        var preferred: [ResistorPair] = []
        var fallback: [ResistorPair] = []

        for r1 in initialCandidates {
            for r2 in initialCandidates {
                let vInit = Double(sourceVoltage) * Double(r2) / Double(r1 + r2)
                let diff = abs(vInit - Double(targetVoltage))
                if !tolerance.matches(actual: vInit, expected: Double(targetVoltage)) {
                    let pair = ResistorPair(r1: r1, r2: r2)
                    fallback.append(pair)
                    if diff >= 0.5 {
                        preferred.append(pair)
                    }
                }
            }
        }

        return rng.pick(from: preferred)
            ?? rng.pick(from: fallback)
            ?? ResistorPair(r1: 6, r2: 6)
    }

    private static func sliderTicks(for spec: SliderParameterSpec) -> [Double] {
        let step = spec.step > 0 ? spec.step : 1.0
        var ticks: [Double] = []
        var value = spec.minValue
        while value <= spec.maxValue + 1e-9 {
            ticks.append(DCChallengeEngine.snapSliderValue(value, spec: spec))
            value += step
        }
        return ticks
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        var x = abs(a)
        var y = abs(b)
        while y != 0 {
            let t = x % y
            x = y
            y = t
        }
        return max(1, x)
    }

    private static func buildWorkedSolution(
        in graph: CircuitGraph,
        measuredVoltage: Double,
        targetVoltage: Double
    ) -> WorkedSolution? {
        guard let vsComp = graph.component(id: sourceID),
              case .dcVoltageSource(let vsVolts) = vsComp.kind,
              let r1Comp = graph.component(id: r1ID),
              case .resistor(let r1Ohms) = r1Comp.kind,
              let r2Comp = graph.component(id: r2ID),
              case .resistor(let r2Ohms) = r2Comp.kind
        else {
            return nil
        }

        let vsText = EngineeringFormatter.compact(vsVolts)
        let r1Text = EngineeringFormatter.compact(r1Ohms)
        let r2Text = EngineeringFormatter.compact(r2Ohms)
        let vOutFixed = EngineeringFormatter.fixed(measuredVoltage, precision: 2)
        let vTargetCompact = EngineeringFormatter.compact(targetVoltage)

        let r1Int = Int(r1Ohms.rounded())
        let r2Int = Int(r2Ohms.rounded())
        let ratioGcd = gcd(r1Int, r2Int)
        let ratioR1 = r1Int / ratioGcd
        let ratioR2 = r2Int / ratioGcd
        let ratioDenom = ratioR1 + ratioR2

        return WorkedSolution(
            formula: "V_out = V_in · R₂ / (R₁ + R₂)",
            substitution: "\(vsText) · \(r2Text) / (\(r1Text) + \(r2Text)) = \(vOutFixed) V",
            resultWithUnits: "\(vOutFixed) V",
            meaning: "Voltage divides proportionally across series resistances.",
            detailedSteps: [
                "Apply the unloaded voltage divider law: V_out = V_in · R₂ / (R₁ + R₂).",
                "Target divider fraction: R₂ / (R₁ + R₂) = \(vTargetCompact) / \(vsText) = \(ratioR2) / \(ratioDenom) (ratio R₁ : R₂ = \(ratioR1) : \(ratioR2)).",
                "With R₁ = \(r1Text) Ω and R₂ = \(r2Text) Ω, V_out = \(vsText) · \(r2Text) / (\(r1Text) + \(r2Text)) = \(vOutFixed) V."
            ]
        )
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        numerator: Int,
        denominator: Int,
        sourceVoltage: Int,
        targetVoltage: Int,
        initialR1: Int,
        initialR2: Int,
        defaultSolutionPair: ResistorPair
    ) -> ChallengeInstance {
        let vDouble = Double(sourceVoltage)
        let vTargetDouble = Double(targetVoltage)
        let r1InitDouble = Double(initialR1)
        let r2InitDouble = Double(initialR2)

        let vsText = "\(sourceVoltage)"
        let vTargetFixedText = EngineeringFormatter.fixed(vTargetDouble, precision: 2)
        let vTargetCompactText = "\(targetVoltage)"
        let r1SolText = "\(defaultSolutionPair.r1)"
        let r2SolText = "\(defaultSolutionPair.r2)"

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: inNodeID, label: "nIn"),
            CircuitNode(id: outNodeID, label: "nOut")
        ]

        let r1SliderSpec = SliderParameterSpec(
            label: "R₁ RESISTANCE",
            minValue: Double(minSliderOhms),
            maxValue: Double(maxSliderOhms),
            step: Double(stepSliderOhms),
            initialValue: r1InitDouble,
            unit: .ohm
        )

        let r2SliderSpec = SliderParameterSpec(
            label: "R₂ RESISTANCE",
            minValue: Double(minSliderOhms),
            maxValue: Double(maxSliderOhms),
            step: Double(stepSliderOhms),
            initialValue: r2InitDouble,
            unit: .ohm
        )

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: inNodeID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: vDouble),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: r1ID,
                label: "R₁",
                positiveTerminal: inNodeID,
                negativeTerminal: outNodeID,
                kind: .resistor(ohms: r1InitDouble),
                faultState: .nominal,
                interactionRole: .slider(r1SliderSpec)
            ),
            CircuitComponent(
                id: r2ID,
                label: "R₂",
                positiveTerminal: outNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: r2InitDouble),
                faultState: .nominal,
                interactionRole: .slider(r2SliderSpec)
            )
        ]

        let probes = [
            CircuitProbe(
                id: vOutProbeID,
                label: "V_out",
                unit: .volt,
                kind: .nodeVoltage(node: outNodeID, reference: .ground),
                displayPrecision: 2,
                showLiveInPreview: true
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                inNodeID: SchematicPoint(x: 0.44, y: 0.16),
                outNodeID: SchematicPoint(x: 0.66, y: 0.50),
                .ground: SchematicPoint(x: 0.44, y: 0.84)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-top-rail",
                    points: [
                        SchematicPoint(x: 0.22, y: 0.36),
                        SchematicPoint(x: 0.22, y: 0.16),
                        SchematicPoint(x: 0.66, y: 0.16),
                        SchematicPoint(x: 0.66, y: 0.21)
                    ],
                    associatedComponentID: r1ID
                ),
                WireSegment(
                    id: "wire-mid-node",
                    points: [
                        SchematicPoint(x: 0.66, y: 0.45),
                        SchematicPoint(x: 0.66, y: 0.55)
                    ],
                    associatedComponentID: r1ID
                ),
                WireSegment(
                    id: "wire-vout-tap",
                    points: [
                        SchematicPoint(x: 0.66, y: 0.50),
                        SchematicPoint(x: 0.82, y: 0.50)
                    ],
                    associatedComponentID: r2ID
                ),
                WireSegment(
                    id: "wire-bottom-rail",
                    points: [
                        SchematicPoint(x: 0.66, y: 0.79),
                        SchematicPoint(x: 0.66, y: 0.84),
                        SchematicPoint(x: 0.22, y: 0.84),
                        SchematicPoint(x: 0.22, y: 0.64)
                    ],
                    associatedComponentID: r2ID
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
                r1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.66, y: 0.33),
                    span: 0.24,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showCurrentArrow: true,
                    currentArrowDirection: .forward
                ),
                r2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.66, y: 0.67),
                    span: 0.24,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showCurrentArrow: true,
                    currentArrowDirection: .forward
                )
            ],
            junctionPoints: [
                SchematicPoint(x: 0.66, y: 0.50),
                SchematicPoint(x: 0.82, y: 0.50)
            ],
            annotations: [
                SchematicAnnotation(
                    id: "vout-label",
                    text: "V_out",
                    position: SchematicPoint(x: 0.92, y: 0.50),
                    style: .nodeLabel
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-05-\(seed)",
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
                body: "An unloaded divider splits supply voltage in proportion to the bottom resistor's fraction of total resistance."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Use V_out = V_in · R₂ / (R₁ + R₂). Any resistor pair with the same ratio gives the same V_out."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Set R₁ and R₂ so R₂ / (R₁ + R₂) = \(numerator) / \(denominator) (keep R₁ : R₂ = \(denominator - numerator) : \(numerator))."
            )
        ]

        let validationPolicy = AnswerValidationPolicy.physicalCondition(
            PhysicalValidationSpec(
                conditions: [
                    .nodeVoltage(
                        nodeID: outNodeID,
                        targetVolts: vTargetDouble,
                        tolerance: ToleranceSpec(absolute: 0.02, relative: 0.0)
                    )
                ]
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "VOLTAGE DIVIDER",
            objectiveText: "Adjust R₁ and R₂ to produce \(vTargetFixedText) V at V_out.",
            primaryButtonTitle: "ENERGIZE",
            editableComponentIDs: [r1ID, r2ID],
            lockedComponentIDs: [],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [],
            liveReadoutProbeIDs: [vOutProbeID],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = WorkedSolution(
            formula: "V_out = V_in · R₂ / (R₁ + R₂)",
            substitution: "\(vsText) · \(r2SolText) / (\(r1SolText) + \(r2SolText)) = \(vTargetFixedText) V",
            resultWithUnits: "\(vTargetFixedText) V",
            meaning: "Voltage divides proportionally across series resistances.",
            detailedSteps: [
                "Apply the unloaded voltage divider law: V_out = V_in · R₂ / (R₁ + R₂).",
                "Target divider fraction: R₂ / (R₁ + R₂) = \(vTargetCompactText) / \(vsText) = \(numerator) / \(denominator) (ratio R₁ : R₂ = \(denominator - numerator) : \(numerator)).",
                "With R₁ = \(r1SolText) Ω and R₂ = \(r2SolText) Ω, V_out = \(vsText) · \(r2SolText) / (\(r1SolText) + \(r2SolText)) = \(vTargetFixedText) V."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "VOLTAGE DIVIDER",
            topicTitle: "Voltage Divider",
            mode: .tuning,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
