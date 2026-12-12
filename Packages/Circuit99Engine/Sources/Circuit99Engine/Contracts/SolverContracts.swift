import Foundation

public struct CircuitSolution: Equatable, Sendable {
    public let nodeVoltages: [NodeID: Double]
    public let branchCurrents: [ComponentID: Double]
    public let deliveredCurrents: [ComponentID: Double]
    public let componentVoltageDrops: [ComponentID: Double]
    public let componentPowers: [ComponentID: Double]
    public let totalSuppliedPower: Double
    public let totalDissipatedPower: Double
    public let powerBalanceResidual: Double
    public let energizedComponents: Set<ComponentID>
    public let conductingComponents: Set<ComponentID>

    public init(
        nodeVoltages: [NodeID: Double],
        branchCurrents: [ComponentID: Double],
        deliveredCurrents: [ComponentID: Double],
        componentVoltageDrops: [ComponentID: Double],
        componentPowers: [ComponentID: Double],
        totalSuppliedPower: Double,
        totalDissipatedPower: Double,
        powerBalanceResidual: Double,
        energizedComponents: Set<ComponentID>,
        conductingComponents: Set<ComponentID>
    ) {
        self.nodeVoltages = nodeVoltages
        self.branchCurrents = branchCurrents
        self.deliveredCurrents = deliveredCurrents
        self.componentVoltageDrops = componentVoltageDrops
        self.componentPowers = componentPowers
        self.totalSuppliedPower = totalSuppliedPower
        self.totalDissipatedPower = totalDissipatedPower
        self.powerBalanceResidual = powerBalanceResidual
        self.energizedComponents = energizedComponents
        self.conductingComponents = conductingComponents
    }
}

public struct OpenCircuitDiagnostics: Equatable, Sendable {
    public let openComponentIDs: Set<ComponentID>
    public let deEnergizedNodeIDs: Set<NodeID>
    public let partialNodeVoltages: [NodeID: Double]
    public let energizedComponents: Set<ComponentID>
    public let description: String

    public init(
        openComponentIDs: Set<ComponentID>,
        deEnergizedNodeIDs: Set<NodeID>,
        partialNodeVoltages: [NodeID: Double],
        energizedComponents: Set<ComponentID>,
        description: String
    ) {
        self.openComponentIDs = openComponentIDs
        self.deEnergizedNodeIDs = deEnergizedNodeIDs
        self.partialNodeVoltages = partialNodeVoltages
        self.energizedComponents = energizedComponents
        self.description = description
    }
}

public enum SolverDiagnosticError: Error, Equatable, Sendable {
    case nonFiniteInput(componentID: ComponentID?)
    case nonPositiveResistance(componentID: ComponentID, value: Double)
    case missingGroundNode
    case unknownTerminalNode(componentID: ComponentID, nodeID: NodeID)
    case duplicateComponentID(ComponentID)
    case conflictingVoltageSources([ComponentID])
    case redundantIdealVoltageLoop([ComponentID])
    case floatingNode(NodeID)
    case openCurrentSourceCutset(ComponentID)
    case singularMatrix(pivotIndex: Int)
    case nonFiniteSolution
    case residualTooLarge(Double)
}

public enum CircuitSolveResult: Equatable, Sendable {
    case solved(CircuitSolution)
    case openCircuit(OpenCircuitDiagnostics)
    case invalid(SolverDiagnosticError)

    public var solution: CircuitSolution? {
        if case .solved(let solution) = self {
            return solution
        }
        return nil
    }
}

public enum EquivalentResistanceResult: Equatable, Sendable {
    case value(ohms: Double)
    case openCircuit
    case shortCircuit
    case invalid(SolverDiagnosticError)
}

public protocol DCCircuitSolving: Sendable {
    func solve(_ graph: CircuitGraph) -> CircuitSolveResult
    func equivalentResistance(
        in graph: CircuitGraph,
        between nodeA: NodeID,
        and nodeB: NodeID
    ) -> EquivalentResistanceResult
}
