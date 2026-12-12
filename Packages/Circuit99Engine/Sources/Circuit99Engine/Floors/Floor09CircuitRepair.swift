import Foundation

/// Generator, validator, diagnostics, and worked solution provider for Floor 09: Circuit Repair.
public enum Floor09CircuitRepair {
    public static let floorID = 9
    public static let generatorVersion = 1
    public static let canonicalSeed: UInt64 = 9001
    public static let defaultSeededReplaySeed: UInt64 = 9101

    public static let sourceID = ComponentID(rawValue: "Vs")
    public static let switchS1ID = ComponentID(rawValue: "S1")
    public static let resistorS2ID = ComponentID(rawValue: "S2")
    public static let resistorS3ID = ComponentID(rawValue: "S3")

    public static let srcNodeID = NodeID(rawValue: "nSrc")
    public static let busNodeID = NodeID(rawValue: "nBus")
    public static let outNodeID = NodeID(rawValue: "nOut")

    public static let vBusProbeID = "V_bus"
    public static let vOutProbeID = "V_out"
    public static let iLoadProbeID = "I_load"

    public enum SeededFaultClass: CaseIterable, Sendable {
        case openS2
        case openS3
        case shortS2
        case wrongResistorS2
        case wrongResistorS3
        case misconfiguredSwitchS1
    }

    private struct CandidateBaseline: Sendable {
        let targetCurrent: Double
        let rS2: Int
        let rS3: Int
        let sourceVoltage: Int
    }

    private static let resistorTrayValues = [2, 4, 6, 8]

    private static let baselinePool: [CandidateBaseline] = {
        let targets = [1.5, 2.0, 3.0, 4.0]
        var pool: [CandidateBaseline] = []
        for iTarget in targets {
            for r2 in resistorTrayValues {
                for r3 in resistorTrayValues {
                    let vRaw = iTarget * Double(r2 + r3)
                    let vRounded = vRaw.rounded()
                    guard abs(vRaw - vRounded) < 1e-9 else { continue }
                    let vInt = Int(vRounded)
                    guard (6...48).contains(vInt) else { continue }
                    pool.append(
                        CandidateBaseline(
                            targetCurrent: iTarget,
                            rS2: r2,
                            rS3: r3,
                            sourceVoltage: vInt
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
                sourceVoltage: 12,
                targetCurrent: 2.0,
                healthyS2: 2,
                healthyS3: 4,
                faultClass: .openS2,
                wrongValueOverride: nil
            )
        }

        let effectiveSeed = seed ?? defaultSeededReplaySeed
        var rng = SeededGenerator(seed: effectiveSeed)
        let baseline = rng.pick(from: baselinePool) ?? CandidateBaseline(
            targetCurrent: 2.0,
            rS2: 2,
            rS3: 4,
            sourceVoltage: 12
        )

        let faultClasses = SeededFaultClass.allCases
        let faultClass = faultClasses[Int((effectiveSeed &- 1) % UInt64(faultClasses.count))]

        var wrongValue: Int?
        switch faultClass {
        case .wrongResistorS2:
            let wrongCandidates = resistorTrayValues.filter { $0 != baseline.rS2 }
            wrongValue = rng.pick(from: wrongCandidates) ?? wrongCandidates.first
        case .wrongResistorS3:
            let wrongCandidates = resistorTrayValues.filter { $0 != baseline.rS3 }
            wrongValue = rng.pick(from: wrongCandidates) ?? wrongCandidates.first
        default:
            break
        }

        return buildInstance(
            seed: effectiveSeed,
            isCanonical: false,
            difficultyClassification: "Standard",
            sourceVoltage: baseline.sourceVoltage,
            targetCurrent: baseline.targetCurrent,
            healthyS2: baseline.rS2,
            healthyS3: baseline.rS3,
            faultClass: faultClass,
            wrongValueOverride: wrongValue
        )
    }

    public static func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        solver: any DCCircuitSolving
    ) -> SubmissionOutcome {
        let effectiveGraph = instance.baseGraph.applying(overrides: workingState.componentOverrides)
        let solveResult = solver.solve(effectiveGraph)

        guard let vsComponent = effectiveGraph.component(id: sourceID),
              case .dcVoltageSource(let vsVolts) = vsComponent.kind,
              let stage = instance.stages.first,
              case .physicalCondition(let spec) = stage.validationPolicy,
              let targetCurrent = extractTargetCurrent(from: spec)
        else {
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Unable to validate Floor 09 stage specification.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }

        let vsFixed = EngineeringFormatter.fixed(vsVolts, precision: 1)
        let targetFixed = EngineeringFormatter.fixed(targetCurrent, precision: 2)

        switch solveResult {
        case .openCircuit(let diag):
            let vBus = diag.partialNodeVoltages[busNodeID] ?? 0.0
            let vOut = diag.partialNodeVoltages[outNodeID] ?? 0.0
            let message: String
            if abs(vBus) <= 0.05 || !diag.energizedComponents.contains(switchS1ID) {
                message = "V_bus is \(EngineeringFormatter.fixed(vBus, precision: 2)) V — power is disconnected before the bus (check S₁)."
            } else if abs(vOut) <= 0.05 {
                message = "V_bus is energized, but 0.00 V reaches the load — series path S₂ is open."
            } else {
                message = "Full voltage appears at V_out with 0.00 A flowing — load branch S₃ is open."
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
                    message: "Circuit configuration creates a short across the supply; install resistive parts in S₂ and S₃.",
                    severity: .warning,
                    countsAsAttempt: true
                )
            )

        case .solved(let solution):
            let vBus = solution.nodeVoltages[busNodeID] ?? 0.0
            let iLoad = abs(solution.branchCurrents[resistorS3ID] ?? 0.0)

            let s2Drop = abs(solution.componentVoltageDrops[resistorS2ID] ?? 0.0)
            let s2Current = abs(solution.branchCurrents[resistorS2ID] ?? 0.0)
            let s2IsShorted = (s2Drop <= 1e-9 && s2Current > 1e-9)
                || effectiveGraph.component(id: resistorS2ID)?.faultState == .shortCircuit

            let s3Drop = abs(solution.componentVoltageDrops[resistorS3ID] ?? 0.0)
            let s3Current = abs(solution.branchCurrents[resistorS3ID] ?? 0.0)
            let s3IsShorted = (s3Drop <= 1e-9 && s3Current > 1e-9)
                || effectiveGraph.component(id: resistorS3ID)?.faultState == .shortCircuit

            if !solution.conductingComponents.contains(switchS1ID) || abs(vBus - vsVolts) > 0.05 {
                return SubmissionOutcome(
                    isAccepted: false,
                    countsAsAttempt: true,
                    feedback: DiagnosticFeedback(
                        message: "V_bus is \(EngineeringFormatter.fixed(vBus, precision: 2)) V instead of \(vsFixed) V — verify switch S₁ is closed.",
                        severity: .warning,
                        countsAsAttempt: true
                    )
                )
            }

            if s2IsShorted || s3IsShorted {
                let message = s2IsShorted
                    ? "Load current is \(EngineeringFormatter.fixed(iLoad, precision: 2)) A — S₂ is shorted (0 V drop across it). Install a healthy resistor."
                    : "S₃ is shorted — install a healthy resistive load in S₃."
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

            if DCChallengeEngine.validatePhysicalSpec(spec, solution: solution) {
                let r2Actual = resistorOhms(resistorS2ID, in: effectiveGraph)
                let r3Actual = resistorOhms(resistorS3ID, in: effectiveGraph)
                let customSolution = makeWorkedSolution(
                    vsVolts: Int(vsVolts.rounded()),
                    rS2: r2Actual,
                    rS3: r3Actual,
                    targetCurrent: targetCurrent
                )
                return SubmissionOutcome(
                    isAccepted: true,
                    countsAsAttempt: true,
                    feedback: nil,
                    advanceToNextStage: false,
                    completedChallenge: true,
                    resolvedSolution: solution,
                    customWorkedSolution: customSolution
                )
            }

            let iLoadFixed = EngineeringFormatter.fixed(iLoad, precision: 2)
            let message: String
            if iLoad > targetCurrent {
                message = "Load current is \(iLoadFixed) A (above \(targetFixed) A). Increase total branch resistance or clear a short."
            } else {
                message = "Load current is \(iLoadFixed) A (below \(targetFixed) A). Lower series + load resistance."
            }
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: true,
                feedback: DiagnosticFeedback(message: message, severity: .warning, countsAsAttempt: true)
            )
        }
    }

    public static func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState
    ) -> ChallengeWorkingState {
        var next = workingState

        guard let vsComponent = instance.baseGraph.component(id: sourceID),
              case .dcVoltageSource(let vsVolts) = vsComponent.kind,
              let stage = instance.stages.first,
              case .physicalCondition(let spec) = stage.validationPolicy,
              let targetCurrent = extractTargetCurrent(from: spec),
              targetCurrent > 0
        else {
            return next
        }

        let targetTotal = Int((vsVolts / targetCurrent).rounded())

        let s2Options = resistorOptions(for: resistorS2ID, in: instance.baseGraph)
        let s3Options = resistorOptions(for: resistorS3ID, in: instance.baseGraph)

        // Prefer keeping healthy S3/S2 values when a valid complement exists
        let currentS2 = nominalResistorOhms(resistorS2ID, in: instance.baseGraph)
        let currentS3 = nominalResistorOhms(resistorS3ID, in: instance.baseGraph)

        var chosenPair: (Int, Int)?
        if let r3 = currentS3, s3Options.contains(r3), s2Options.contains(targetTotal - r3) {
            chosenPair = (targetTotal - r3, r3)
        } else if let r2 = currentS2, s2Options.contains(r2), s3Options.contains(targetTotal - r2) {
            chosenPair = (r2, targetTotal - r2)
        } else {
            outer: for r2 in s2Options {
                for r3 in s3Options where r2 + r3 == targetTotal {
                    chosenPair = (r2, r3)
                    break outer
                }
            }
        }

        next.componentOverrides[switchS1ID] = ComponentOverride(
            kind: .idealSwitch(isClosed: true),
            faultState: .nominal
        )
        if let (r2, r3) = chosenPair {
            next.componentOverrides[resistorS2ID] = ComponentOverride(
                kind: .resistor(ohms: Double(r2)),
                faultState: .nominal
            )
            next.componentOverrides[resistorS3ID] = ComponentOverride(
                kind: .resistor(ohms: Double(r3)),
                faultState: .nominal
            )
        }

        return next
    }

    private static func extractTargetCurrent(from spec: PhysicalValidationSpec) -> Double? {
        for condition in spec.conditions {
            if case .componentCurrentMagnitude(let id, let target, _) = condition, id == resistorS3ID {
                return target
            }
        }
        return nil
    }

    private static func resistorOhms(_ id: ComponentID, in graph: CircuitGraph) -> Int {
        guard let c = graph.component(id: id), case .resistor(let ohms) = c.kind else { return 0 }
        return Int(ohms.rounded())
    }

    private static func nominalResistorOhms(_ id: ComponentID, in graph: CircuitGraph) -> Int? {
        guard let c = graph.component(id: id),
              c.faultState == .nominal,
              case .resistor(let ohms) = c.kind
        else {
            return nil
        }
        return Int(ohms.rounded())
    }

    private static func resistorOptions(for id: ComponentID, in graph: CircuitGraph) -> [Int] {
        guard let c = graph.component(id: id),
              case .replaceableSlot(let spec) = c.interactionRole
        else {
            return resistorTrayValues
        }
        return spec.availableOptions.compactMap { option in
            guard option.faultState == .nominal, case .resistor(let ohms) = option.kind else { return nil }
            return Int(ohms.rounded())
        }
    }

    private static func makeWorkedSolution(
        vsVolts: Int,
        rS2: Int,
        rS3: Int,
        targetCurrent: Double
    ) -> WorkedSolution {
        let iFixed = EngineeringFormatter.fixed(targetCurrent, precision: 2)
        return WorkedSolution(
            formula: "I = V / (R_S2 + R_S3)",
            substitution: "I = \(vsVolts) V / (\(rS2) Ω + \(rS3) Ω) = \(iFixed) A",
            resultWithUnits: "\(iFixed) A",
            meaning: "Tracing node voltages isolates open, shorted, and misvalued components.",
            detailedSteps: [
                "Confirm bus switch S₁ is closed so V_bus equals \(vsVolts) V.",
                "Ensure neither S₂ nor S₃ is open or shorted, giving a closed series path of \(rS2 + rS3) Ω.",
                "Verify load current: I_S3 = \(vsVolts) V / (\(rS2) Ω + \(rS3) Ω) = \(iFixed) A."
            ]
        )
    }

    private static func buildInstance(
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        sourceVoltage: Int,
        targetCurrent: Double,
        healthyS2: Int,
        healthyS3: Int,
        faultClass: SeededFaultClass,
        wrongValueOverride: Int?
    ) -> ChallengeInstance {
        let vsFixed = EngineeringFormatter.fixed(Double(sourceVoltage), precision: 1)
        let targetFixed = EngineeringFormatter.fixed(targetCurrent, precision: 2)
        let rTotal = healthyS2 + healthyS3

        let switchOptions = [
            SlotPartOption(id: "sw-closed", label: "Closed Switch", kind: .idealSwitch(isClosed: true), faultState: .nominal),
            SlotPartOption(id: "sw-open", label: "Open Switch", kind: .idealSwitch(isClosed: false), faultState: .nominal)
        ]

        let resistorOptions = resistorTrayValues.map { ohms in
            SlotPartOption(id: "r-\(ohms)", label: "\(ohms) Ω", kind: .resistor(ohms: Double(ohms)), faultState: .nominal)
        }

        var s1Closed = true
        var s2Ohms = healthyS2
        var s2Fault: ComponentFaultState = .nominal
        var s3Ohms = healthyS3
        var s3Fault: ComponentFaultState = .nominal
        let tier3Hint: String

        switch faultClass {
        case .openS2:
            s2Fault = .openCircuit
            tier3Hint = "V_bus is \(vsFixed) V while V_out is 0.00 V, so current is blocked across S₂. Ensure R_S2 + R_S3 = \(rTotal) Ω."
        case .openS3:
            s3Fault = .openCircuit
            tier3Hint = "Full \(vsFixed) V appears at V_out with 0.00 A flowing, so load S₃ is open. Ensure R_S2 + R_S3 = \(rTotal) Ω."
        case .shortS2:
            s2Fault = .shortCircuit
            tier3Hint = "V_out equals V_bus (\(vsFixed) V) with excess current — S₂ is shorted. Replace S₂ so R_S2 + R_S3 = \(rTotal) Ω."
        case .wrongResistorS2:
            s2Ohms = wrongValueOverride ?? (healthyS2 == 2 ? 8 : 2)
            tier3Hint = "All paths conduct, but load current is off-target — adjust S₂ or S₃ so R_S2 + R_S3 = \(rTotal) Ω."
        case .wrongResistorS3:
            s3Ohms = wrongValueOverride ?? (healthyS3 == 4 ? 8 : 4)
            tier3Hint = "All paths conduct, but load current is off-target — adjust S₂ or S₃ so R_S2 + R_S3 = \(rTotal) Ω."
        case .misconfiguredSwitchS1:
            s1Closed = false
            tier3Hint = "V_bus reads 0.00 V because switch S₁ is open before the bus. Close S₁ and keep R_S2 + R_S3 = \(rTotal) Ω."
        }

        let nodes = [
            CircuitNode(id: .ground, label: "gnd"),
            CircuitNode(id: srcNodeID, label: "nSrc"),
            CircuitNode(id: busNodeID, label: "nBus"),
            CircuitNode(id: outNodeID, label: "nOut")
        ]

        let components = [
            CircuitComponent(
                id: sourceID,
                label: "Vs",
                positiveTerminal: srcNodeID,
                negativeTerminal: .ground,
                kind: .dcVoltageSource(volts: Double(sourceVoltage)),
                faultState: .nominal,
                interactionRole: .fixed
            ),
            CircuitComponent(
                id: switchS1ID,
                label: "S₁",
                positiveTerminal: srcNodeID,
                negativeTerminal: busNodeID,
                kind: .idealSwitch(isClosed: s1Closed),
                faultState: .nominal,
                interactionRole: .replaceableSlot(SlotSpec(slotLabel: "SLOT S₁ · SWITCH", availableOptions: switchOptions))
            ),
            CircuitComponent(
                id: resistorS2ID,
                label: "S₂",
                positiveTerminal: busNodeID,
                negativeTerminal: outNodeID,
                kind: .resistor(ohms: Double(s2Ohms)),
                faultState: s2Fault,
                interactionRole: .replaceableSlot(SlotSpec(slotLabel: "SLOT S₂ · SERIES", availableOptions: resistorOptions))
            ),
            CircuitComponent(
                id: resistorS3ID,
                label: "S₃",
                positiveTerminal: outNodeID,
                negativeTerminal: .ground,
                kind: .resistor(ohms: Double(s3Ohms)),
                faultState: s3Fault,
                interactionRole: .replaceableSlot(SlotSpec(slotLabel: "SLOT S₃ · LOAD", availableOptions: resistorOptions))
            )
        ]

        let probes = [
            CircuitProbe(
                id: vBusProbeID,
                label: "V_bus",
                unit: .volt,
                kind: .nodeVoltage(node: busNodeID, reference: .ground),
                displayPrecision: 2,
                showLiveInPreview: true
            ),
            CircuitProbe(
                id: vOutProbeID,
                label: "V_out",
                unit: .volt,
                kind: .nodeVoltage(node: outNodeID, reference: .ground),
                displayPrecision: 2,
                showLiveInPreview: true
            ),
            CircuitProbe(
                id: iLoadProbeID,
                label: "I_load",
                unit: .ampere,
                kind: .componentCurrent(componentID: resistorS3ID),
                displayPrecision: 2,
                showLiveInPreview: true
            )
        ]

        let presentation = CircuitPresentation(
            nodePositions: [
                srcNodeID: SchematicPoint(x: 0.14, y: 0.24),
                busNodeID: SchematicPoint(x: 0.53, y: 0.24),
                outNodeID: SchematicPoint(x: 0.85, y: 0.24),
                .ground: SchematicPoint(x: 0.50, y: 0.78)
            ],
            wireSegments: [
                WireSegment(
                    id: "wire-vs-to-s1",
                    points: [
                        SchematicPoint(x: 0.14, y: 0.36),
                        SchematicPoint(x: 0.14, y: 0.24),
                        SchematicPoint(x: 0.25, y: 0.24)
                    ],
                    associatedComponentID: switchS1ID
                ),
                WireSegment(
                    id: "wire-s1-to-s2",
                    points: [
                        SchematicPoint(x: 0.45, y: 0.24),
                        SchematicPoint(x: 0.61, y: 0.24)
                    ],
                    associatedComponentID: switchS1ID
                ),
                WireSegment(
                    id: "wire-s2-to-s3",
                    points: [
                        SchematicPoint(x: 0.81, y: 0.24),
                        SchematicPoint(x: 0.85, y: 0.24),
                        SchematicPoint(x: 0.85, y: 0.38)
                    ],
                    associatedComponentID: resistorS2ID
                ),
                WireSegment(
                    id: "wire-s3-to-gnd",
                    points: [
                        SchematicPoint(x: 0.85, y: 0.66),
                        SchematicPoint(x: 0.85, y: 0.78),
                        SchematicPoint(x: 0.14, y: 0.78),
                        SchematicPoint(x: 0.14, y: 0.64)
                    ],
                    associatedComponentID: resistorS3ID
                )
            ],
            componentLayouts: [
                sourceID: ComponentLayout(
                    center: SchematicPoint(x: 0.14, y: 0.50),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .left,
                    showPolarityMarkers: true
                ),
                switchS1ID: ComponentLayout(
                    center: SchematicPoint(x: 0.35, y: 0.24),
                    span: 0.20,
                    orientation: .horizontal,
                    labelAnchor: .top
                ),
                resistorS2ID: ComponentLayout(
                    center: SchematicPoint(x: 0.71, y: 0.24),
                    span: 0.20,
                    orientation: .horizontal,
                    labelAnchor: .top
                ),
                resistorS3ID: ComponentLayout(
                    center: SchematicPoint(x: 0.85, y: 0.52),
                    span: 0.28,
                    orientation: .vertical,
                    labelAnchor: .left
                )
            ],
            junctionPoints: [
                SchematicPoint(x: 0.53, y: 0.24),
                SchematicPoint(x: 0.85, y: 0.24)
            ],
            annotations: [
                SchematicAnnotation(
                    id: "vbus-node",
                    text: "V_bus",
                    position: SchematicPoint(x: 0.53, y: 0.41),
                    style: .nodeLabel
                ),
                SchematicAnnotation(
                    id: "vout-node",
                    text: "V_out",
                    position: SchematicPoint(x: 0.89, y: 0.14),
                    style: .nodeLabel
                )
            ]
        )

        let baseGraph = CircuitGraph(
            id: "floor-09-\(seed)",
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
                body: "Compare V_bus, V_out, and I_load: unexpected voltage drops or zero current reveal where conduction fails."
            ),
            HintTier(
                tier: 2,
                title: "METHOD",
                body: "Open paths drop full voltage with 0 A current; shorted series paths pass excess current with 0 V drop across them."
            ),
            HintTier(
                tier: 3,
                title: "GUIDED STEP",
                body: tier3Hint
            )
        ]

        let validationPolicy = AnswerValidationPolicy.physicalCondition(
            PhysicalValidationSpec(
                conditions: [
                    .componentConducting(componentID: switchS1ID),
                    .nodeVoltage(
                        nodeID: busNodeID,
                        targetVolts: Double(sourceVoltage),
                        tolerance: ToleranceSpec(absolute: 0.05, relative: 0.0)
                    ),
                    .componentNotShorted(componentID: resistorS2ID),
                    .componentNotShorted(componentID: resistorS3ID),
                    .componentCurrentMagnitude(
                        componentID: resistorS3ID,
                        targetAmperes: targetCurrent,
                        tolerance: ToleranceSpec(absolute: 0.02, relative: 0.0)
                    )
                ]
            )
        )

        let stage = ChallengeStage(
            stageIndex: 0,
            title: "CIRCUIT REPAIR",
            objectiveText: "Restore \(targetFixed) A to load S₃ while keeping V_bus = \(vsFixed) V.",
            primaryButtonTitle: "RESTORE POWER",
            editableComponentIDs: [switchS1ID, resistorS2ID, resistorS3ID],
            lockedComponentIDs: [],
            usesNumericKeypad: false,
            keypadUnit: nil,
            keypadAllowsSign: false,
            hiddenProbeIDs: [],
            liveReadoutProbeIDs: [vBusProbeID, vOutProbeID, iLoadProbeID],
            validationPolicy: validationPolicy,
            hints: hints
        )

        let workedSolution = makeWorkedSolution(
            vsVolts: sourceVoltage,
            rS2: healthyS2,
            rS3: healthyS3,
            targetCurrent: targetCurrent
        )

        return ChallengeInstance(
            floorID: floorID,
            generatorVersion: generatorVersion,
            seed: seed,
            isCanonical: isCanonical,
            difficultyClassification: difficultyClassification,
            title: "CIRCUIT REPAIR",
            topicTitle: "Circuit Repair",
            mode: .repair,
            baseGraph: baseGraph,
            stages: [stage],
            workedSolution: workedSolution
        )
    }
}
