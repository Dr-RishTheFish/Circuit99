import Foundation

enum EffectiveBranch: Equatable, Sendable {
    case open
    case resistor(ohms: Double)
    case voltageDefined(volts: Double)
    case currentSource(amperes: Double)
}

struct ClassifiedComponent: Sendable {
    let component: CircuitComponent
    let effectiveBranch: EffectiveBranch
}

struct MNASystem: Sendable {
    let graph: CircuitGraph
    let classifiedComponents: [ClassifiedComponent]
    let activeNodeIDs: [NodeID]
    let nodeIndexByID: [NodeID: Int]
    let voltageBranchComponents: [CircuitComponent]
    let voltageBranchIndexByID: [ComponentID: Int]
    let matrix: [Double]
    let rhs: [Double]
    let dimension: Int
    let openComponentIDs: Set<ComponentID>
    let deEnergizedNodeIDs: Set<NodeID>
    let activeComponentIDs: Set<ComponentID>
    let conductingComponentIDs: Set<ComponentID>
}

/// Validates DC circuit topology and constructs Modified Nodal Analysis matrices.
public struct MNASystemBuilder: Sendable {
    private static let voltageLoopTolerance: Double = 1e-9

    public init() {}

    static func validateAndClassify(_ graph: CircuitGraph) -> Result<[ClassifiedComponent], SolverDiagnosticError> {
        let knownNodeIDs = Set(graph.nodes.map(\.id))
        guard knownNodeIDs.contains(graph.groundNode) else {
            return .failure(.missingGroundNode)
        }

        var seenComponentIDs: Set<ComponentID> = []
        var classified: [ClassifiedComponent] = []
        classified.reserveCapacity(graph.components.count)

        for component in graph.components {
            if !seenComponentIDs.insert(component.id).inserted {
                return .failure(.duplicateComponentID(component.id))
            }
            if !knownNodeIDs.contains(component.positiveTerminal) {
                return .failure(.unknownTerminalNode(componentID: component.id, nodeID: component.positiveTerminal))
            }
            if !knownNodeIDs.contains(component.negativeTerminal) {
                return .failure(.unknownTerminalNode(componentID: component.id, nodeID: component.negativeTerminal))
            }

            switch classify(component) {
            case .success(let effective):
                classified.append(ClassifiedComponent(component: component, effectiveBranch: effective))
            case .failure(let error):
                return .failure(error)
            }
        }

        if let loopError = checkVoltageDefinedLoops(in: graph, classified: classified) {
            return .failure(loopError)
        }

        return .success(classified)
    }

    static func build(_ graph: CircuitGraph) -> Result<MNASystem, SolverDiagnosticError> {
        let classified: [ClassifiedComponent]
        switch validateAndClassify(graph) {
        case .success(let items):
            classified = items
        case .failure(let error):
            return .failure(error)
        }

        var openComponentIDs: Set<ComponentID> = []
        var conductingComponentIDs: Set<ComponentID> = []
        var conductingAdjacency: [NodeID: [NodeID]] = [:]
        var allNodeIDs = Set(graph.nodes.map(\.id))

        for item in classified {
            let c = item.component
            allNodeIDs.insert(c.positiveTerminal)
            allNodeIDs.insert(c.negativeTerminal)

            switch item.effectiveBranch {
            case .open:
                openComponentIDs.insert(c.id)
            case .resistor, .voltageDefined:
                conductingComponentIDs.insert(c.id)
                conductingAdjacency[c.positiveTerminal, default: []].append(c.negativeTerminal)
                conductingAdjacency[c.negativeTerminal, default: []].append(c.positiveTerminal)
            case .currentSource:
                conductingComponentIDs.insert(c.id)
            }
        }

        // Connected components of conducting (non-open, non-current-source) graph.
        let conductingComponentsByNode = computeConnectedComponents(
            nodes: graph.nodes.map(\.id),
            adjacency: conductingAdjacency
        )
        let groundComponentIndex = conductingComponentsByNode[graph.groundNode] ?? -1
        let groundReachableNodes = Set(
            conductingComponentsByNode.compactMap { nodeID, compIdx in
                compIdx == groundComponentIndex ? nodeID : nil
            }
        )

        // Check active current-source cutsets: both terminals of any non-zero current source
        // must belong to the ground-connected conducting component.
        for item in classified {
            if case .currentSource(let amperes) = item.effectiveBranch, abs(amperes) > 0.0 {
                let posReachable = groundReachableNodes.contains(item.component.positiveTerminal)
                let negReachable = groundReachableNodes.contains(item.component.negativeTerminal)
                if !posReachable || !negReachable {
                    return .failure(.openCurrentSourceCutset(item.component.id))
                }
            }
        }

        // Check open-adjacency vs floating islands for any nodes unreachable from ground in G_C.
        var fullAdjacency = conductingAdjacency
        for item in classified where item.effectiveBranch == .open {
            let c = item.component
            fullAdjacency[c.positiveTerminal, default: []].append(c.negativeTerminal)
            fullAdjacency[c.negativeTerminal, default: []].append(c.positiveTerminal)
        }
        let fullComponentsByNode = computeConnectedComponents(
            nodes: graph.nodes.map(\.id),
            adjacency: fullAdjacency
        )
        let groundFullComponent = fullComponentsByNode[graph.groundNode] ?? -1

        // Group ungrounded conducting components to verify whether they are strictly behind
        // open branches (de-energized passive islands) or invalid floating islands.
        var nodesByConductingComp: [Int: [NodeID]] = [:]
        for node in graph.nodes {
            if let comp = conductingComponentsByNode[node.id] {
                nodesByConductingComp[comp, default: []].append(node.id)
            }
        }

        for node in graph.nodes {
            let nodeID = node.id
            if groundReachableNodes.contains(nodeID) {
                continue
            }

            let compIdx = conductingComponentsByNode[nodeID] ?? -1
            let compNodes = nodesByConductingComp[compIdx] ?? [nodeID]
            let compNodeSet = Set(compNodes)

            let hasConductingElement = classified.contains { item in
                switch item.effectiveBranch {
                case .resistor, .voltageDefined:
                    return compNodeSet.contains(item.component.positiveTerminal)
                        || compNodeSet.contains(item.component.negativeTerminal)
                case .open, .currentSource:
                    return false
                }
            }

            let hasActiveVoltageSource = classified.contains { item in
                if case .voltageDefined(let volts) = item.effectiveBranch, abs(volts) > voltageLoopTolerance {
                    return compNodeSet.contains(item.component.positiveTerminal)
                        || compNodeSet.contains(item.component.negativeTerminal)
                }
                return false
            }

            if hasActiveVoltageSource {
                return .failure(.floatingNode(nodeID))
            }

            let connectedViaOpenToGround = fullComponentsByNode[nodeID] == groundFullComponent
            if hasConductingElement && !connectedViaOpenToGround {
                return .failure(.floatingNode(nodeID))
            }
        }

        // Identify nodes strictly de-energized (no conducting path without crossing ground
        // to any non-zero voltage source or non-zero current source).
        let sourceEnergizedNodes = computeSourceReachableNodesExcludingGround(
            groundNode: graph.groundNode,
            nodes: graph.nodes.map(\.id),
            classified: classified,
            groundReachableNodes: groundReachableNodes
        )

        var deEnergizedNodeIDs: Set<NodeID> = []
        for node in graph.nodes where node.id != graph.groundNode {
            if !groundReachableNodes.contains(node.id) || !sourceEnergizedNodes.contains(node.id) {
                deEnergizedNodeIDs.insert(node.id)
            }
        }

        // Build MNA unknown ordering for ground-reachable non-ground nodes and branches.
        let activeNodeIDs = graph.nodes
            .map(\.id)
            .filter { $0 != graph.groundNode && groundReachableNodes.contains($0) }

        var nodeIndexByID: [NodeID: Int] = [:]
        nodeIndexByID.reserveCapacity(activeNodeIDs.count)
        for (index, nodeID) in activeNodeIDs.enumerated() {
            nodeIndexByID[nodeID] = index
        }

        var activeComponentIDs: Set<ComponentID> = []
        var voltageBranchComponents: [CircuitComponent] = []
        var voltageBranchIndexByID: [ComponentID: Int] = [:]

        for item in classified {
            let c = item.component
            guard groundReachableNodes.contains(c.positiveTerminal) && groundReachableNodes.contains(c.negativeTerminal) else {
                continue
            }
            switch item.effectiveBranch {
            case .open:
                break
            case .resistor, .currentSource:
                activeComponentIDs.insert(c.id)
            case .voltageDefined:
                activeComponentIDs.insert(c.id)
                let auxIndex = voltageBranchComponents.count
                voltageBranchComponents.append(c)
                voltageBranchIndexByID[c.id] = auxIndex
            }
        }

        let numNodes = activeNodeIDs.count
        let numBranches = voltageBranchComponents.count
        let dimension = numNodes + numBranches
        var matrix = Array(repeating: 0.0, count: dimension * dimension)
        var rhs = Array(repeating: 0.0, count: dimension)

        for item in classified {
            let c = item.component
            guard activeComponentIDs.contains(c.id) else { continue }
            let posIdx = nodeIndexByID[c.positiveTerminal]
            let negIdx = nodeIndexByID[c.negativeTerminal]

            switch item.effectiveBranch {
            case .open:
                break

            case .resistor(let ohms):
                let conductance = 1.0 / ohms
                if let a = posIdx {
                    matrix[a * dimension + a] += conductance
                }
                if let b = negIdx {
                    matrix[b * dimension + b] += conductance
                }
                if let a = posIdx, let b = negIdx {
                    matrix[a * dimension + b] -= conductance
                    matrix[b * dimension + a] -= conductance
                }

            case .voltageDefined(let volts):
                guard let k = voltageBranchIndexByID[c.id] else { continue }
                let m = numNodes + k
                if let a = posIdx {
                    matrix[a * dimension + m] += 1.0
                    matrix[m * dimension + a] += 1.0
                }
                if let b = negIdx {
                    matrix[b * dimension + m] -= 1.0
                    matrix[m * dimension + b] -= 1.0
                }
                rhs[m] = volts

            case .currentSource(let amperes):
                if let a = posIdx {
                    rhs[a] -= amperes
                }
                if let b = negIdx {
                    rhs[b] += amperes
                }
            }
        }

        return .success(
            MNASystem(
                graph: graph,
                classifiedComponents: classified,
                activeNodeIDs: activeNodeIDs,
                nodeIndexByID: nodeIndexByID,
                voltageBranchComponents: voltageBranchComponents,
                voltageBranchIndexByID: voltageBranchIndexByID,
                matrix: matrix,
                rhs: rhs,
                dimension: dimension,
                openComponentIDs: openComponentIDs,
                deEnergizedNodeIDs: deEnergizedNodeIDs,
                activeComponentIDs: activeComponentIDs,
                conductingComponentIDs: conductingComponentIDs
            )
        )
    }

    private static func classify(_ component: CircuitComponent) -> Result<EffectiveBranch, SolverDiagnosticError> {
        // Validate numeric finiteness regardless of fault state.
        switch component.kind {
        case .resistor(let ohms):
            guard ohms.isFinite else {
                return .failure(.nonFiniteInput(componentID: component.id))
            }
            if component.faultState == .nominal && ohms <= 0.0 {
                return .failure(.nonPositiveResistance(componentID: component.id, value: ohms))
            }
        case .dcVoltageSource(let volts):
            guard volts.isFinite else {
                return .failure(.nonFiniteInput(componentID: component.id))
            }
        case .dcCurrentSource(let amperes):
            guard amperes.isFinite else {
                return .failure(.nonFiniteInput(componentID: component.id))
            }
        case .idealSwitch, .idealWire:
            break
        }

        switch component.faultState {
        case .openCircuit:
            return .success(.open)

        case .shortCircuit:
            if case .dcVoltageSource(let volts) = component.kind, abs(volts) > voltageLoopTolerance {
                return .failure(.conflictingVoltageSources([component.id]))
            }
            return .success(.voltageDefined(volts: 0.0))

        case .nominal:
            switch component.kind {
            case .resistor(let ohms):
                return .success(.resistor(ohms: ohms))
            case .dcVoltageSource(let volts):
                return .success(.voltageDefined(volts: volts))
            case .dcCurrentSource(let amperes):
                return .success(.currentSource(amperes: amperes))
            case .idealSwitch(let isClosed):
                return .success(isClosed ? .voltageDefined(volts: 0.0) : .open)
            case .idealWire:
                return .success(.voltageDefined(volts: 0.0))
            }
        }
    }

    private struct VoltageEdge {
        let componentID: ComponentID
        let pos: NodeID
        let neg: NodeID
        let volts: Double
    }

    private static func checkVoltageDefinedLoops(
        in graph: CircuitGraph,
        classified: [ClassifiedComponent]
    ) -> SolverDiagnosticError? {
        var edges: [VoltageEdge] = []
        var adjacency: [NodeID: [Int]] = [:]

        for item in classified {
            if case .voltageDefined(let volts) = item.effectiveBranch {
                let idx = edges.count
                let edge = VoltageEdge(
                    componentID: item.component.id,
                    pos: item.component.positiveTerminal,
                    neg: item.component.negativeTerminal,
                    volts: volts
                )
                edges.append(edge)
                adjacency[edge.pos, default: []].append(idx)
                if edge.neg != edge.pos {
                    adjacency[edge.neg, default: []].append(idx)
                }
            }
        }

        guard !edges.isEmpty else { return nil }

        var visited: Set<NodeID> = []
        var potential: [NodeID: Double] = [:]
        var parentNode: [NodeID: NodeID] = [:]
        var parentEdge: [NodeID: ComponentID] = [:]
        var depth: [NodeID: Int] = [:]
        var treeEdgeIndices: Set<Int> = []

        var orderedStarts: [NodeID] = [graph.groundNode]
        orderedStarts.append(contentsOf: graph.nodes.map(\.id).filter { $0 != graph.groundNode })

        for start in orderedStarts {
            guard !visited.contains(start), adjacency[start] != nil else { continue }
            visited.insert(start)
            potential[start] = 0.0
            depth[start] = 0
            var queue: [NodeID] = [start]
            var head = 0

            while head < queue.count {
                let u = queue[head]
                head += 1

                for edgeIdx in adjacency[u] ?? [] {
                    let edge = edges[edgeIdx]
                    let v = (edge.pos == u) ? edge.neg : edge.pos
                    if !visited.contains(v) {
                        visited.insert(v)
                        treeEdgeIndices.insert(edgeIdx)
                        let uPot = potential[u] ?? 0.0
                        // v_pos - v_neg = edge.volts
                        potential[v] = (edge.pos == u) ? (uPot - edge.volts) : (uPot + edge.volts)
                        parentNode[v] = u
                        parentEdge[v] = edge.componentID
                        depth[v] = (depth[u] ?? 0) + 1
                        queue.append(v)
                    }
                }
            }
        }

        var firstRedundantLoop: [ComponentID]?

        for (edgeIdx, edge) in edges.enumerated() where !treeEdgeIndices.contains(edgeIdx) {
            let cycleIDs = collectCycleComponentIDs(
                nonTreeEdge: edge,
                parentNode: parentNode,
                parentEdge: parentEdge,
                depth: depth
            )
            let treeDrop = (potential[edge.pos] ?? 0.0) - (potential[edge.neg] ?? 0.0)
            let mismatch = abs(treeDrop - edge.volts)
            if mismatch > voltageLoopTolerance {
                return .conflictingVoltageSources(cycleIDs)
            } else if firstRedundantLoop == nil {
                firstRedundantLoop = cycleIDs
            }
        }

        if let redundant = firstRedundantLoop {
            return .redundantIdealVoltageLoop(redundant)
        }
        return nil
    }

    private static func collectCycleComponentIDs(
        nonTreeEdge: VoltageEdge,
        parentNode: [NodeID: NodeID],
        parentEdge: [NodeID: ComponentID],
        depth: [NodeID: Int]
    ) -> [ComponentID] {
        var u = nonTreeEdge.pos
        var v = nonTreeEdge.neg
        var collected: [ComponentID] = [nonTreeEdge.componentID]

        if u == v {
            return collected
        }

        var du = depth[u] ?? 0
        var dv = depth[v] ?? 0

        while du > dv {
            if let e = parentEdge[u], let p = parentNode[u] {
                collected.append(e)
                u = p
                du -= 1
            } else {
                break
            }
        }

        while dv > du {
            if let e = parentEdge[v], let p = parentNode[v] {
                collected.append(e)
                v = p
                dv -= 1
            } else {
                break
            }
        }

        while u != v {
            if let eu = parentEdge[u], let pu = parentNode[u] {
                collected.append(eu)
                u = pu
            } else {
                break
            }
            if let ev = parentEdge[v], let pv = parentNode[v] {
                collected.append(ev)
                v = pv
            } else {
                break
            }
        }

        return collected
    }

    private static func computeConnectedComponents(
        nodes: [NodeID],
        adjacency: [NodeID: [NodeID]]
    ) -> [NodeID: Int] {
        var result: [NodeID: Int] = [:]
        var nextComponent = 0

        for start in nodes where result[start] == nil {
            result[start] = nextComponent
            var queue: [NodeID] = [start]
            var head = 0
            while head < queue.count {
                let u = queue[head]
                head += 1
                for v in adjacency[u] ?? [] where result[v] == nil {
                    result[v] = nextComponent
                    queue.append(v)
                }
            }
            nextComponent += 1
        }
        return result
    }

    private static func computeSourceReachableNodesExcludingGround(
        groundNode: NodeID,
        nodes: [NodeID],
        classified: [ClassifiedComponent],
        groundReachableNodes: Set<NodeID>
    ) -> Set<NodeID> {
        var nonGroundAdjacency: [NodeID: [NodeID]] = [:]
        var seedNodes: [NodeID] = []

        for item in classified {
            let c = item.component
            let pos = c.positiveTerminal
            let neg = c.negativeTerminal

            switch item.effectiveBranch {
            case .open:
                break
            case .resistor:
                if pos != groundNode && neg != groundNode {
                    nonGroundAdjacency[pos, default: []].append(neg)
                    nonGroundAdjacency[neg, default: []].append(pos)
                }
            case .voltageDefined(let volts):
                if pos != groundNode && neg != groundNode {
                    nonGroundAdjacency[pos, default: []].append(neg)
                    nonGroundAdjacency[neg, default: []].append(pos)
                }
                if abs(volts) > voltageLoopTolerance {
                    if pos != groundNode && groundReachableNodes.contains(pos) {
                        seedNodes.append(pos)
                    }
                    if neg != groundNode && groundReachableNodes.contains(neg) {
                        seedNodes.append(neg)
                    }
                }
            case .currentSource(let amperes):
                if abs(amperes) > 0.0 {
                    if pos != groundNode && groundReachableNodes.contains(pos) {
                        seedNodes.append(pos)
                    }
                    if neg != groundNode && groundReachableNodes.contains(neg) {
                        seedNodes.append(neg)
                    }
                }
            }
        }

        var visited: Set<NodeID> = [groundNode]
        var queue = seedNodes.filter { visited.insert($0).inserted }
        var head = 0
        while head < queue.count {
            let u = queue[head]
            head += 1
            for v in nonGroundAdjacency[u] ?? [] where groundReachableNodes.contains(v) && visited.insert(v).inserted {
                queue.append(v)
            }
        }
        return visited
    }
}
