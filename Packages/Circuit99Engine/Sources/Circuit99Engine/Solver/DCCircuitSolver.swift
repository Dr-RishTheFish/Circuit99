import Foundation

/// Pure-Swift DC Modified Nodal Analysis (MNA) circuit solver.
public struct DCCircuitSolver: DCCircuitSolving, Sendable {
    private static let zeroThreshold: Double = 1e-9

    public init() {}

    public func solve(_ graph: CircuitGraph) -> CircuitSolveResult {
        let system: MNASystem
        switch MNASystemBuilder.build(graph) {
        case .success(let built):
            system = built
        case .failure(let error):
            return .invalid(error)
        }

        let solutionVector: [Double]
        switch LinearSystemSolver.solve(
            matrix: system.matrix,
            rhs: system.rhs,
            dimension: system.dimension
        ) {
        case .success(let x):
            solutionVector = x
        case .failure(let error):
            return .invalid(error)
        }

        let numNodes = system.activeNodeIDs.count

        var nodeVoltages: [NodeID: Double] = [:]
        nodeVoltages.reserveCapacity(graph.nodes.count)
        for node in graph.nodes {
            if node.id == graph.groundNode {
                nodeVoltages[node.id] = 0.0
            } else if let idx = system.nodeIndexByID[node.id] {
                nodeVoltages[node.id] = normalizeZero(solutionVector[idx])
            } else {
                nodeVoltages[node.id] = 0.0
            }
        }

        var branchCurrents: [ComponentID: Double] = [:]
        var deliveredCurrents: [ComponentID: Double] = [:]
        var componentVoltageDrops: [ComponentID: Double] = [:]
        var componentPowers: [ComponentID: Double] = [:]
        var energizedComponents: Set<ComponentID> = []

        var totalSuppliedPower = 0.0
        var totalDissipatedPower = 0.0
        var hasActiveSource = false
        var maxResistorOrLoadCurrent = 0.0
        var maxSourceCurrent = 0.0

        for item in system.classifiedComponents {
            let c = item.component
            let vPos = nodeVoltages[c.positiveTerminal] ?? 0.0
            let vNeg = nodeVoltages[c.negativeTerminal] ?? 0.0
            let vDrop = normalizeZero(vPos - vNeg)

            let current: Double
            let isConducting = system.conductingComponentIDs.contains(c.id)
                && system.activeComponentIDs.contains(c.id)

            switch item.effectiveBranch {
            case .open:
                current = 0.0

            case .resistor(let ohms):
                if system.activeComponentIDs.contains(c.id) {
                    current = normalizeZero(vDrop / ohms)
                    maxResistorOrLoadCurrent = max(maxResistorOrLoadCurrent, abs(current))
                } else {
                    current = 0.0
                }

            case .voltageDefined(let volts):
                if abs(volts) > Self.zeroThreshold {
                    hasActiveSource = true
                }
                if let auxIdx = system.voltageBranchIndexByID[c.id] {
                    current = normalizeZero(solutionVector[numNodes + auxIdx])
                    if abs(volts) > Self.zeroThreshold {
                        maxSourceCurrent = max(maxSourceCurrent, abs(current))
                    }
                } else {
                    current = 0.0
                }

            case .currentSource(let amperes):
                if abs(amperes) > Self.zeroThreshold {
                    hasActiveSource = true
                }
                if system.activeComponentIDs.contains(c.id) {
                    current = normalizeZero(amperes)
                    maxSourceCurrent = max(maxSourceCurrent, abs(current))
                } else {
                    current = 0.0
                }
            }

            let power = normalizeZero(vDrop * current)

            branchCurrents[c.id] = current
            deliveredCurrents[c.id] = normalizeZero(-current)
            componentVoltageDrops[c.id] = vDrop
            componentPowers[c.id] = power

            if power < 0.0 {
                totalSuppliedPower += -power
            } else if power > 0.0 {
                totalDissipatedPower += power
            }

            let isLiveTerminal = abs(vPos) > Self.zeroThreshold || abs(vNeg) > Self.zeroThreshold
            if isConducting && (abs(current) > Self.zeroThreshold || abs(vDrop) > Self.zeroThreshold || isLiveTerminal) {
                energizedComponents.insert(c.id)
            }
        }

        let powerBalanceResidual = abs(totalSuppliedPower - totalDissipatedPower)
        let powerTolerance = 1e-6 * max(1.0, totalSuppliedPower + totalDissipatedPower)
        if !powerBalanceResidual.isFinite || powerBalanceResidual > powerTolerance {
            return .invalid(.residualTooLarge(powerBalanceResidual))
        }

        // Distinguish valid open-circuit interruption from active solved circuits:
        // When open branches exist and the entire load path is interrupted
        // (zero power dissipated and zero source current flowing), or when nodes
        // sit isolated behind open branches with no energized load path, report `.openCircuit`.
        let hasActiveLoadPath = totalDissipatedPower > Self.zeroThreshold
            || maxResistorOrLoadCurrent > Self.zeroThreshold
            || maxSourceCurrent > Self.zeroThreshold

        if !system.openComponentIDs.isEmpty && (!hasActiveLoadPath || (!hasActiveSource && !system.deEnergizedNodeIDs.isEmpty)) {
            let diagnostics = OpenCircuitDiagnostics(
                openComponentIDs: system.openComponentIDs,
                deEnergizedNodeIDs: system.deEnergizedNodeIDs,
                partialNodeVoltages: nodeVoltages,
                energizedComponents: energizedComponents,
                description: openCircuitDescription(
                    openIDs: system.openComponentIDs,
                    deEnergizedNodes: system.deEnergizedNodeIDs
                )
            )
            return .openCircuit(diagnostics)
        }

        let solution = CircuitSolution(
            nodeVoltages: nodeVoltages,
            branchCurrents: branchCurrents,
            deliveredCurrents: deliveredCurrents,
            componentVoltageDrops: componentVoltageDrops,
            componentPowers: componentPowers,
            totalSuppliedPower: normalizeZero(totalSuppliedPower),
            totalDissipatedPower: normalizeZero(totalDissipatedPower),
            powerBalanceResidual: normalizeZero(powerBalanceResidual),
            energizedComponents: energizedComponents,
            conductingComponents: system.conductingComponentIDs
        )
        return .solved(solution)
    }

    public func equivalentResistance(
        in graph: CircuitGraph,
        between nodeA: NodeID,
        and nodeB: NodeID
    ) -> EquivalentResistanceResult {
        EquivalentResistanceAnalyzer.analyze(in: graph, between: nodeA, and: nodeB)
    }

    private func normalizeZero(_ value: Double) -> Double {
        value == 0.0 ? 0.0 : value
    }

    private func openCircuitDescription(
        openIDs: Set<ComponentID>,
        deEnergizedNodes: Set<NodeID>
    ) -> String {
        let openList = openIDs.map(\.rawValue).sorted().joined(separator: ", ")
        if deEnergizedNodes.isEmpty {
            return "Open path across [\(openList)]; zero load current flowing."
        }
        let nodeList = deEnergizedNodes.map(\.rawValue).sorted().joined(separator: ", ")
        return "Open path across [\(openList)]; nodes [\(nodeList)] de-energized."
    }
}
