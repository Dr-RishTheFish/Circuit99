import Foundation

/// Default pure-Swift implementation of `ChallengeEngine` for DC circuit floors.
public struct DCChallengeEngine: ChallengeEngine, Sendable {
    public let solver: any DCCircuitSolving

    public init(solver: any DCCircuitSolving = DCCircuitSolver()) {
        self.solver = solver
    }

    public func floorDescriptors() -> [FloorDescriptor] {
        FloorCatalog.descriptors
    }

    public func makeChallenge(
        floorID: Int,
        seed: UInt64? = nil,
        preferCanonical: Bool = true
    ) throws -> ChallengeInstance {
        switch floorID {
        case 1:
            return Floor01OhmsLaw.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 2:
            return Floor02SeriesCircuits.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 3:
            return Floor03ParallelCircuits.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 4:
            return Floor04ElectricalPower.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 5:
            return Floor05VoltageDivider.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 6:
            return Floor06KCL.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 7:
            return Floor07KVL.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 8:
            return Floor08MixedCircuits.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 9:
            return Floor09CircuitRepair.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        case 10:
            return Floor10RestoreWorkshop.makeChallenge(seed: seed, preferCanonical: preferCanonical)
        default:
            throw ChallengeEngineError.invalidFloorID(floorID)
        }
    }

    public func apply(
        _ interaction: ChallengeInteraction,
        to state: ChallengeWorkingState,
        in instance: ChallengeInstance
    ) -> ChallengeWorkingState {
        var next = state

        switch interaction {
        case .setResistorValue(let componentID, let ohms):
            guard ohms.isFinite else { return next }
            guard !next.lockedComponentIDs.contains(componentID) else { return next }
            guard let component = instance.baseGraph.component(id: componentID) else { return next }

            let effectiveOhms: Double
            if case .slider(let spec) = component.interactionRole {
                effectiveOhms = Self.snapSliderValue(ohms, spec: spec)
            } else {
                guard ohms > 0 else { return next }
                effectiveOhms = ohms
            }

            next.componentOverrides[componentID] = ComponentOverride(
                kind: .resistor(ohms: effectiveOhms),
                faultState: .nominal
            )
            return next

        case .selectSlot(let componentID):
            if let componentID {
                guard !next.lockedComponentIDs.contains(componentID) else { return next }
                guard let component = instance.baseGraph.component(id: componentID),
                      case .replaceableSlot = component.interactionRole
                else {
                    return next
                }
            }
            next.selectedSlotID = componentID
            return next

        case .assignSlotOption(let componentID, let option):
            guard !next.lockedComponentIDs.contains(componentID) else { return next }
            guard let component = instance.baseGraph.component(id: componentID),
                  case .replaceableSlot(let spec) = component.interactionRole,
                  spec.availableOptions.contains(option)
            else {
                return next
            }
            next.componentOverrides[componentID] = ComponentOverride(
                kind: option.kind,
                faultState: option.faultState
            )
            return next

        case .setNumericalInput(let input):
            next.numericalInput = input
            return next
        }
    }

    public func evaluatePreview(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengePreview {
        let effectiveGraph = instance.baseGraph.applying(overrides: workingState.componentOverrides)
        let solveResult = solver.solve(effectiveGraph)

        let clampedIndex = min(max(0, stageIndex), max(0, instance.stages.count - 1))
        let stage = instance.stages.isEmpty ? nil : instance.stages[clampedIndex]
        let hiddenProbeIDs = stage?.hiddenProbeIDs ?? []

        let candidateProbes = effectiveGraph.probes.filter { probe in
            probe.showLiveInPreview && !hiddenProbeIDs.contains(probe.id)
        }

        let orderedProbes: [CircuitProbe]
        if let stage, !stage.liveReadoutProbeIDs.isEmpty {
            let orderMap = Dictionary(
                uniqueKeysWithValues: stage.liveReadoutProbeIDs.enumerated().map { ($0.element, $0.offset) }
            )
            orderedProbes = candidateProbes.sorted { lhs, rhs in
                let leftOrder = orderMap[lhs.id] ?? Int.max
                let rightOrder = orderMap[rhs.id] ?? Int.max
                return leftOrder < rightOrder
            }
        } else {
            orderedProbes = candidateProbes
        }

        let measurements = orderedProbes.compactMap { probe in
            measureProbe(probe, in: effectiveGraph, solveResult: solveResult)
        }

        return ChallengePreview(
            effectiveGraph: effectiveGraph,
            solveResult: solveResult,
            liveMeasurements: measurements
        )
    }

    public func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> SubmissionOutcome {
        switch instance.floorID {
        case 1:
            return Floor01OhmsLaw.submit(for: instance, workingState: workingState, solver: solver)
        case 2:
            return Floor02SeriesCircuits.submit(for: instance, workingState: workingState, solver: solver)
        case 3:
            return Floor03ParallelCircuits.submit(for: instance, workingState: workingState, solver: solver)
        case 4:
            return Floor04ElectricalPower.submit(for: instance, workingState: workingState, solver: solver)
        case 5:
            return Floor05VoltageDivider.submit(for: instance, workingState: workingState, solver: solver)
        case 6:
            return Floor06KCL.submit(for: instance, workingState: workingState, solver: solver)
        case 7:
            return Floor07KVL.submit(for: instance, workingState: workingState, solver: solver)
        case 8:
            return Floor08MixedCircuits.submit(for: instance, workingState: workingState, solver: solver)
        case 9:
            return Floor09CircuitRepair.submit(for: instance, workingState: workingState, solver: solver)
        case 10:
            return Floor10RestoreWorkshop.submit(
                for: instance,
                workingState: workingState,
                stageIndex: stageIndex,
                solver: solver
            )
        default:
            return SubmissionOutcome(
                isAccepted: false,
                countsAsAttempt: false,
                feedback: DiagnosticFeedback(
                    message: "Floor \(instance.floorID) is not implemented in this build.",
                    severity: .warning,
                    countsAsAttempt: false
                )
            )
        }
    }

    public func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengeWorkingState {
        switch instance.floorID {
        case 1:
            return Floor01OhmsLaw.revealSolutionState(for: instance, workingState: workingState)
        case 2:
            return Floor02SeriesCircuits.revealSolutionState(for: instance, workingState: workingState)
        case 3:
            return Floor03ParallelCircuits.revealSolutionState(for: instance, workingState: workingState)
        case 4:
            return Floor04ElectricalPower.revealSolutionState(for: instance, workingState: workingState)
        case 5:
            return Floor05VoltageDivider.revealSolutionState(for: instance, workingState: workingState)
        case 6:
            return Floor06KCL.revealSolutionState(for: instance, workingState: workingState)
        case 7:
            return Floor07KVL.revealSolutionState(for: instance, workingState: workingState)
        case 8:
            return Floor08MixedCircuits.revealSolutionState(for: instance, workingState: workingState)
        case 9:
            return Floor09CircuitRepair.revealSolutionState(for: instance, workingState: workingState)
        case 10:
            return Floor10RestoreWorkshop.revealSolutionState(
                for: instance,
                workingState: workingState,
                stageIndex: stageIndex
            )
        default:
            return workingState
        }
    }

    static func snapSliderValue(_ value: Double, spec: SliderParameterSpec) -> Double {
        let clamped = min(spec.maxValue, max(spec.minValue, value))
        guard spec.step > 0 else { return clamped }
        let steps = ((clamped - spec.minValue) / spec.step).rounded()
        let snapped = min(spec.maxValue, max(spec.minValue, spec.minValue + steps * spec.step))
        return (snapped * 1_000_000.0).rounded() / 1_000_000.0
    }

    /// Evaluates an `AnswerValidationPolicy` against a solved circuit or numeric input.
    static func validatePhysicalSpec(
        _ spec: PhysicalValidationSpec,
        solution: CircuitSolution
    ) -> Bool {
        for condition in spec.conditions {
            switch condition {
            case .componentCurrentMagnitude(let componentID, let targetAmperes, let tolerance):
                let actual = abs(solution.branchCurrents[componentID] ?? 0.0)
                if !tolerance.matches(actual: actual, expected: targetAmperes) {
                    return false
                }
            case .componentDeliveredCurrent(let componentID, let targetAmperes, let tolerance):
                let actual = solution.deliveredCurrents[componentID] ?? 0.0
                if !tolerance.matches(actual: actual, expected: targetAmperes) {
                    return false
                }
            case .componentPower(let componentID, let targetWatts, let tolerance):
                let actual = solution.componentPowers[componentID] ?? 0.0
                if !tolerance.matches(actual: actual, expected: targetWatts) {
                    return false
                }
            case .nodeVoltage(let nodeID, let targetVolts, let tolerance):
                let actual = solution.nodeVoltages[nodeID] ?? 0.0
                if !tolerance.matches(actual: actual, expected: targetVolts) {
                    return false
                }
            case .componentConducting(let componentID):
                if !solution.conductingComponents.contains(componentID) {
                    return false
                }
            case .componentNotShorted(let componentID):
                let drop = abs(solution.componentVoltageDrops[componentID] ?? 0.0)
                let current = abs(solution.branchCurrents[componentID] ?? 0.0)
                if drop <= 1e-9 && current > 1e-9 {
                    return false
                }
            }
        }
        return true
    }

    enum NumericalCheckResult: Equatable, Sendable {
        case parsed(Double)
        case feedback(DiagnosticFeedback)
    }

    static func validateNumericalInput(
        _ rawInput: String,
        spec: NumericalValidationSpec
    ) -> NumericalCheckResult {
        switch NumericalInputParser.parse(rawInput) {
        case .empty:
            return .feedback(
                DiagnosticFeedback(
                    message: "Enter a value in \(spec.unit.accessibilityName) before verifying.",
                    severity: .formatPrompt,
                    countsAsAttempt: false
                )
            )
        case .incomplete(let token):
            return .feedback(
                DiagnosticFeedback(
                    message: "Complete the numeric entry \"\(token)\" before verifying.",
                    severity: .formatPrompt,
                    countsAsAttempt: false
                )
            )
        case .invalid(let reason):
            return .feedback(
                DiagnosticFeedback(
                    message: reason,
                    severity: .formatPrompt,
                    countsAsAttempt: false
                )
            )
        case .valid(let parsed):
            return .parsed(parsed)
        }
    }

    static func matchesNumericalSpec(
        _ parsedValue: Double,
        spec: NumericalValidationSpec
    ) -> Bool {
        switch spec.roundingPolicy {
        case .exactOrTerminating:
            return spec.tolerance.matches(actual: parsedValue, expected: spec.expectedValue)
        case .roundedToPlaces(let places):
            let scale = pow(10.0, Double(max(0, places)))
            let roundedExpected = (spec.expectedValue * scale).rounded() / scale
            return spec.tolerance.matches(actual: parsedValue, expected: roundedExpected)
        }
    }

    private func measureProbe(
        _ probe: CircuitProbe,
        in graph: CircuitGraph,
        solveResult: CircuitSolveResult
    ) -> LiveMeasurement? {
        let numericValue: Double

        switch probe.kind {
        case .nodeVoltage(let node, let reference):
            switch solveResult {
            case .solved(let solution):
                let vNode = solution.nodeVoltages[node] ?? 0.0
                let vRef = reference.flatMap { solution.nodeVoltages[$0] } ?? 0.0
                numericValue = vNode - vRef
            case .openCircuit(let diag):
                let vNode = diag.partialNodeVoltages[node] ?? 0.0
                let vRef = reference.flatMap { diag.partialNodeVoltages[$0] } ?? 0.0
                numericValue = vNode - vRef
            case .invalid:
                return nil
            }

        case .componentCurrent(let componentID):
            switch solveResult {
            case .solved(let solution):
                numericValue = solution.branchCurrents[componentID] ?? 0.0
            case .openCircuit:
                numericValue = 0.0
            case .invalid:
                return nil
            }

        case .componentDeliveredCurrent(let componentID):
            switch solveResult {
            case .solved(let solution):
                numericValue = solution.deliveredCurrents[componentID] ?? 0.0
            case .openCircuit:
                numericValue = 0.0
            case .invalid:
                return nil
            }

        case .componentVoltageDrop(let componentID):
            switch solveResult {
            case .solved(let solution):
                numericValue = solution.componentVoltageDrops[componentID] ?? 0.0
            case .openCircuit(let diag):
                guard let component = graph.component(id: componentID) else { return nil }
                let vPos = diag.partialNodeVoltages[component.positiveTerminal] ?? 0.0
                let vNeg = diag.partialNodeVoltages[component.negativeTerminal] ?? 0.0
                numericValue = vPos - vNeg
            case .invalid:
                return nil
            }

        case .componentPower(let componentID):
            switch solveResult {
            case .solved(let solution):
                numericValue = solution.componentPowers[componentID] ?? 0.0
            case .openCircuit:
                numericValue = 0.0
            case .invalid:
                return nil
            }

        case .equivalentResistance(let nodeA, let nodeB):
            switch EquivalentResistanceAnalyzer.loadEquivalentResistance(in: graph, between: nodeA, and: nodeB) {
            case .value(let ohms):
                numericValue = ohms
            case .shortCircuit:
                numericValue = 0.0
            case .openCircuit, .invalid:
                return nil
            }
        }

        return LiveMeasurement(
            id: probe.id,
            label: probe.label,
            formattedValue: EngineeringFormatter.fixed(numericValue, precision: probe.displayPrecision),
            unit: probe.unit,
            numericValue: numericValue
        )
    }
}
