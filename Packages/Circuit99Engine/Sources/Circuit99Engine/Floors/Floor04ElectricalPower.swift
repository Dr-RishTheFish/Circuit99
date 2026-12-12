import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 04: Electrical Power.
public enum Floor04ElectricalPower {
    public static let floorID = 4
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 4001
    public static let defaultSeededReplaySeed: UInt64 = 4101

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let loadID = ComponentID(rawValue: "R_load")
    public static let topNodeID = NodeID(rawValue: "nTop")
    public static let powerProbeID = "P_load"

    private struct CandidateParameters: Sendable {
        let targetCurrent: Double
        let solutionResistance: Int
        let sourceVoltage: Int
        let targetPower: Int
    }

    private static let candidatePool: [CandidateParameters] = {
        let currents = [1.0, 1.5, 2.0, 3.0, 4.0]
        let resistances = [2, 3, 4, 5, 6, 8, 9, 10, 12]
        var pool: [CandidateParameters] = []
        for iTarget in currents {
            for rSol in resistances {
                let vRaw = iTarget * Double(rSol)
                let vRounded = vRaw.rounded()
                guard abs(vRaw - vRounded) < 1e-9 else { continue }
                let vInt = Int(vRounded)
                guard (6...36).contains(vInt) else { continue }

                let pRaw = Double(vInt) * iTarget
                let pRounded = pRaw.rounded()
                guard abs(pRaw - pRounded) < 1e-9 else { continue }
                let pInt = Int(pRounded)

                pool.append(
                    CandidateParameters(
                        targetCurrent: iTarget,
                        solutionResistance: rSol,
                        sourceVoltage: vInt,
                        targetPower: pInt
                    )
                )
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
                targetPower: 24,
                targetCurrent: 2.0,
                solutionResistance: 6,
                optionValues: [3, 4, 6, 12, 18],
                initialResistance: 12
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let picked = rng.pick(from: candidatePool) ?? CandidateParameters(
            targetCurrent: 2.0,
            solutionResistance: 6,
            sourceVoltage: 12,
            targetPower: 24
        )

        let tolerance = ToleranceSpec(absolute: 0.1, relative: 0.005)
        let distractors = selectDistractors(
            solutionResistance: picked.solutionResistance,
            sourceVoltage: picked.sourceVoltage,
            targetPower: picked.targetPower,
            tolerance: tolerance,
            rng: &rng
        )
        let optionValues = (distractors + [picked.solutionResistance]).sorted()
        let initialResistance = rng.pick(from: distractors) ?? distractors[0]

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            sourceVoltage: picked.sourceVoltage,
            targetPower: picked.targetPower,
            targetCurrent: picked.targetCurrent,
            solutionResistance: picked.solutionResistance,
            optionValues: optionValues,
            initialResistance: initialResistance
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
                    message: "The load path is open; install a valid resistive load to close the circuit.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )
        }

        guard let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let targetCondition = physicalSpec.conditions.first,
              case .componentPower(let compID, let targetWatts, let tolerance) = targetCondition
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Floor 04 stage specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let measuredPower = solution.componentPowers[compID] ?? 0.0
        if tolerance.matches(actual: measuredPower, expected: targetWatts) {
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

        let measuredText = EngineeringFormatter.fixed(measuredPower, precision: 1)
        let targetText = EngineeringFormatter.compact(targetWatts)
        let message: String
        if measuredPower < targetWatts {
            message = "Load delivers \(measuredText) W, below the \(targetText) W target. Choose a smaller resistance."
        } else {
            message = "Load delivers \(measuredText) W, exceeding the \(targetText) W target. Choose a higher resistance."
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
              let loadComponent = instance.baseGraph.component(id: loadID),
              let stage = instance.stages.first,
              case .physicalCondition(let physicalSpec) = stage.validationPolicy,
              let condition = physicalSpec.conditions.first,
              case .componentPower(_, let targetWatts, _) = condition,
              targetWatts > 0
        else {
            return next
        }

        let targetOhms = (volts * volts) / targetWatts
        if case .replaceableSlot(let slotSpec) = loadComponent.interactionRole,
           let bestOption = closestResistorOption(to: targetOhms, in: slotSpec.availableOptions) {
            next.componentOverrides[loadID] = ComponentOverride(
                kind: bestOption.kind,
                faultState: bestOption.faultState
            )
        } else {
            next.componentOverrides[loadID] = ComponentOverride(
                kind: .resistor(ohms: targetOhms),
                faultState: .nominal
            )
        }
        return next
    }

    private static func selectDistractors(
        solutionResistance: Int,
        sourceVoltage: Int,
        targetPower: Int,
        tolerance: ToleranceSpec,
        rng: inout SeededGenerator
    ) -> [Int] {
        func isValidDistractor(_ candidate: Int) -> Bool {
            guard candidate >= 1, candidate != solutionResistance else { return false }
            let deliveredPower = Double(sourceVoltage * sourceVoltage) / Double(candidate)
            return !tolerance.matches(actual: deliveredPower, expected: Double(targetPower))
        }

        let smallerPool = (1..<solutionResistance).filter(isValidDistractor)
        let preferredLarger = [
            solutionResistance + 2,
            solutionResistance + 3,
            solutionResistance + 4,
            solutionResistance + 6,
            (solutionResistance * 3) / 2,
            solutionResistance * 2,
            solutionResistance * 3,
            sourceVoltage,
            4, 6, 8, 9, 10, 12, 15, 16, 18, 20, 24, 27, 30, 36
        ]
        var largerSet: Set<Int> = []
        var largerPool: [Int] = []
        for value in preferredLarger where value > solutionResistance && value <= 48 && isValidDistractor(value) {
            if largerSet.insert(value).inserted {
                largerPool.append(value)
            }
        }
        if largerPool.count < 3 {
            for value in (solutionResistance + 1)...48 where isValidDistractor(value) {
                if largerSet.insert(value).inserted {
                    largerPool.append(value)
                }
            }
        }

        var chosen: [Int] = []
        var chosenSet: Set<Int> = []

        // Guarantee at least 1 smaller and at least 2 larger distractors so solution is never an extreme.
        let smallerTargetCount = smallerPool.count >= 2 ? rng.nextInt(in: 1...2) : min(1, smallerPool.count)
        var remainingSmaller = smallerPool
        while chosen.count < smallerTargetCount && !remainingSmaller.isEmpty {
            let idx = rng.nextIndex(upperBound: remainingSmaller.count)
            let picked = remainingSmaller.remove(at: idx)
            if chosenSet.insert(picked).inserted {
                chosen.append(picked)
            }
        }

        var remainingLarger = largerPool
        while chosen.count < 4 && !remainingLarger.isEmpty {
            let idx = rng.nextIndex(upperBound: remainingLarger.count)
            let picked = remainingLarger.remove(at: idx)
            if chosenSet.insert(picked).inserted {
                chosen.append(picked)
            }
        }

        var fallback = 1
        while chosen.count < 4 {
            if isValidDistractor(fallback) && chosenSet.insert(fallback).inserted {
                chosen.append(fallback)
            }
            fallback += 1
        }

        return chosen
    }

    private static func closestResistorOption(
        to targetOhms: Double,
        in options: [SlotPartOption]
    ) -> SlotPartOption? {
        var best: SlotPartOption?
        var bestDistance = Double.infinity
        for option in options where option.faultState == .nominal {
            if case .resistor(let ohms) = option.kind {
                let distance = abs(ohms - targetOhms)
                if distance < bestDistance {
                    bestDistance = distance
                    best = option
                }
            }
        }
        return best
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        sourceVoltage: Int,
        targetPower: Int,
        targetCurrent: Double,
        solutionResistance: Int,
        optionValues: [Int],
        initialResistance: Int
    ) -> ChallengeInstance {
        let vDouble = Double(sourceVoltage)
        let pTargetDouble = Double(targetPower)
        let rInitDouble = Double(initialResistance)

        let vsText = "\(sourceVoltage)"
        let pTargetText = "\(targetPower)"
        let pFixedText = EngineeringFormatter.fixed(pTargetDouble, precision: 1)
        let rSolText = "\(solutionResistance)"
        let iFixedText = EngineeringFormatter.fixed(targetCurrent, precision: 2)
        let vSquaredText = "\(sourceVoltage * sourceVoltage)"

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: topNodeID, label: "nTop")
        ]

        let partOptions = optionValues.map { ohms in
            SlotPartOption(
                id: "r-\(ohms)",
                label: "\(ohms) Ω",
                kind: .resistor(ohms: Double(ohms)),
                faultState: .nominal
            )
        }

        let slotSpec = SlotSpec(
            slotLabel: "LOAD RESISTOR",
            availableOptions: partOptions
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
                id: loadID,
                label: "R_L",
                positiveTerminal: topNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: rInitDouble),
                faultState: .nominal,
                interactionRole: .replaceableSlot(slotSpec)
            )
        ]

        let probes = [
            CircuitProbe(
                id: powerProbeID,
                label: "P",
                unit: .watt,
                kind: .componentPower(componentID: loadID),
                displayPrecision: 1,
                showLiveInPreview: true
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                topNodeID: SchematicPoint(x: 0.48, y: 0.20),
                .ground: SchematicPoint(x: 0.48, y: 0.80)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-top-rail",
                    points: [
                        SchematicPoint(x: 0.22, y: 0.36),
                        SchematicPoint(x: 0.22, y: 0.20),
                        SchematicPoint(x: 0.74, y: 0.20),
                        SchematicPoint(x: 0.74, y: 0.35)
                    ],
                    associatedComponentID: loadID
                ),
                WireSegment(
                    id: "wire-bottom-rail",
                    points: [
                        SchematicPoint(x: 0.74, y: 0.65),
                        SchematicPoint(x: 0.74, y: 0.80),
                        SchematicPoint(x: 0.22, y: 0.80),
                        SchematicPoint(x: 0.22, y: 0.64)
                    ],
                    associatedComponentID: loadID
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
                loadID: ComponentLayout(
                    center: SchematicPoint(x: 0.74, y: 0.50),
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
            id: "floor-04-\(seed)",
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
                body: "With fixed supply voltage, lower resistance increases current and raises dissipated power."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Power across a resistor is P = V² / R, which rearranges to R = V² / P."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: "Divide (\(vsText) V)² by \(pTargetText) W to choose the matching load."
            )
        ]

        let validationPolicy = AnswerValidationPolicy.physicalCondition(
            PhysicalValidationSpec(
                conditions: [
                    .componentPower(
                        componentID: loadID,
                        targetWatts: pTargetDouble,
                        tolerance: ToleranceSpec(absolute: 0.1, relative: 0.005)
                    )
                ]
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "ELECTRICAL POWER",
            objectiveText: "Select the load resistor that delivers \(pTargetText) W.",
            primaryButtonTitle: "ENERGIZE",
            editableComponentIDs: [loadID],
            lockedComponentIDs: [],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [],
            liveReadoutProbeIDs: [powerProbeID],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = WorkedSolution(
            formula: "P = V² / R",
            substitution: "R = \(vsText)² / \(pTargetText) = \(rSolText) Ω",
            resultWithUnits: "\(rSolText) Ω",
            meaning: "Power scales inversely with resistance when voltage is held constant.",
            detailedSteps: [
                "Relate load power, voltage, and resistance: P = V² / R.",
                "Rearrange to solve for load resistance: R = V² / P.",
                "Substitute V = \(vsText) V and P = \(pTargetText) W: R = \(vSquaredText) / \(pTargetText) = \(rSolText) Ω (P = \(pFixedText) W, I = \(iFixedText) A)."
            ]
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "ELECTRICAL POWER",
            topicTitle: "Electrical Power",
            mode: .tuning,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
