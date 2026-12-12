import Foundation

/// Computes two-terminal equivalent resistance by zeroing independent sources
/// and injecting a 1 A test current source under MNA.
public struct EquivalentResistanceAnalyzer: Sendable {
    public init() {}

    /// Standard two-terminal equivalent resistance: zeros independent voltage sources (0 V short),
    /// opens independent current sources, and applies a 1 A test source from `nodeB` to `nodeA`.
    public static func analyze(
        in graph: CircuitGraph,
        between nodeA: NodeID,
        and nodeB: NodeID
    ) -> EquivalentResistanceResult {
        analyze(in: graph, between: nodeA, and: nodeB, excludingComponentIDs: [])
    }

    /// Computes equivalent load resistance between `nodeA` and `nodeB` while excluding
    /// specific source components (such as an ideal source connected directly across the measurement port).
    public static func loadEquivalentResistance(
        in graph: CircuitGraph,
        between nodeA: NodeID,
        and nodeB: NodeID
    ) -> EquivalentResistanceResult {
        let portVoltageSources = Set(
            graph.components.compactMap { component -> ComponentID? in
                guard component.faultState == .nominal else { return nil }
                if case .dcVoltageSource = component.kind {
                    let matchesDirect =
                        (component.positiveTerminal == nodeA && component.negativeTerminal == nodeB)
                        || (component.positiveTerminal == nodeB && component.negativeTerminal == nodeA)
                    return matchesDirect ? component.id : nil
                }
                return nil
            }
        )
        return analyze(in: graph, between: nodeA, and: nodeB, excludingComponentIDs: portVoltageSources)
    }

    public static func analyze(
        in graph: CircuitGraph,
        between nodeA: NodeID,
        and nodeB: NodeID,
        excludingComponentIDs: Set<ComponentID>
    ) -> EquivalentResistanceResult {
        let knownNodeIDs = Set(graph.nodes.map(\.id))
        guard knownNodeIDs.contains(nodeA) else {
            return .invalid(.unknownTerminalNode(componentID: ComponentID(rawValue: "probe_A"), nodeID: nodeA))
        }
        guard knownNodeIDs.contains(nodeB) else {
            return .invalid(.unknownTerminalNode(componentID: ComponentID(rawValue: "probe_B"), nodeID: nodeB))
        }

        if let validationError = validatePassiveGraph(graph, excludingComponentIDs: excludingComponentIDs) {
            return .invalid(validationError)
        }

        if nodeA == nodeB {
            return .shortCircuit
        }

        // Build disjoint-set over 0 V links (ideal wires, closed switches, shorted parts,
        // and passive-zeroed independent voltage sources).
        var parent: [NodeID: NodeID] = [:]
        for node in graph.nodes {
            parent[node.id] = node.id
        }

        func find(_ x: NodeID) -> NodeID {
            var root = x
            while let p = parent[root], p != root {
                root = p
            }
            var curr = x
            while let p = parent[curr], p != root {
                parent[curr] = root
                curr = p
            }
            return root
        }

        func unite(_ a: NodeID, _ b: NodeID) {
            let ra = find(a)
            let rb = find(b)
            if ra != rb {
                parent[ra] = rb
            }
        }

        var resistors: [(pos: NodeID, neg: NodeID, ohms: Double)] = []

        for component in graph.components where !excludingComponentIDs.contains(component.id) {
            switch component.faultState {
            case .openCircuit:
                continue
            case .shortCircuit:
                unite(component.positiveTerminal, component.negativeTerminal)
            case .nominal:
                switch component.kind {
                case .resistor(let ohms):
                    resistors.append((component.positiveTerminal, component.negativeTerminal, ohms))
                case .dcVoltageSource, .idealWire:
                    unite(component.positiveTerminal, component.negativeTerminal)
                case .idealSwitch(let isClosed):
                    if isClosed {
                        unite(component.positiveTerminal, component.negativeTerminal)
                    }
                case .dcCurrentSource:
                    // Independent current sources become open circuits when deactivated.
                    continue
                }
            }
        }

        let rootA = find(nodeA)
        let rootB = find(nodeB)
        if rootA == rootB {
            return .shortCircuit
        }

        // Find connected component of supernodes reachable from rootA via resistors.
        var supernodeAdjacency: [NodeID: [(neighbor: NodeID, conductance: Double)]] = [:]
        for resistor in resistors {
            let u = find(resistor.pos)
            let v = find(resistor.neg)
            guard u != v else { continue }
            let g = 1.0 / resistor.ohms
            supernodeAdjacency[u, default: []].append((v, g))
            supernodeAdjacency[v, default: []].append((u, g))
        }

        var reachableSupernodes: Set<NodeID> = [rootA]
        var queue: [NodeID] = [rootA]
        var head = 0
        while head < queue.count {
            let u = queue[head]
            head += 1
            for edge in supernodeAdjacency[u] ?? [] {
                if reachableSupernodes.insert(edge.neighbor).inserted {
                    queue.append(edge.neighbor)
                }
            }
        }

        guard reachableSupernodes.contains(rootB) else {
            return .openCircuit
        }

        // Order non-reference supernodes in the connected component of {rootA, rootB}.
        var orderedSupernodes: [NodeID] = []
        for node in graph.nodes {
            let root = find(node.id)
            if root != rootB && reachableSupernodes.contains(root) && !orderedSupernodes.contains(root) {
                orderedSupernodes.append(root)
            }
        }

        var indexBySupernode: [NodeID: Int] = [:]
        for (idx, supernode) in orderedSupernodes.enumerated() {
            indexBySupernode[supernode] = idx
        }

        let n = orderedSupernodes.count
        var matrix = Array(repeating: 0.0, count: n * n)
        var rhs = Array(repeating: 0.0, count: n)

        for resistor in resistors {
            let u = find(resistor.pos)
            let v = find(resistor.neg)
            guard u != v, reachableSupernodes.contains(u), reachableSupernodes.contains(v) else { continue }
            let g = 1.0 / resistor.ohms
            if let i = indexBySupernode[u] {
                matrix[i * n + i] += g
            }
            if let j = indexBySupernode[v] {
                matrix[j * n + j] += g
            }
            if let i = indexBySupernode[u], let j = indexBySupernode[v] {
                matrix[i * n + j] -= g
                matrix[j * n + i] -= g
            }
        }

        guard let indexA = indexBySupernode[rootA] else {
            return .shortCircuit
        }
        // Inject +1.0 A from reference nodeB into nodeA -> v(nodeA) = R_eq * 1.0 A.
        rhs[indexA] = 1.0

        switch LinearSystemSolver.solve(matrix: matrix, rhs: rhs, dimension: n) {
        case .success(let x):
            let req = x[indexA]
            guard req.isFinite, req >= 0.0 else {
                return .invalid(.nonFiniteSolution)
            }
            return .value(ohms: req)
        case .failure(let error):
            return .invalid(error)
        }
    }

    private static func validatePassiveGraph(
        _ graph: CircuitGraph,
        excludingComponentIDs: Set<ComponentID>
    ) -> SolverDiagnosticError? {
        let knownNodes = Set(graph.nodes.map(\.id))
        var seenIDs: Set<ComponentID> = []

        for component in graph.components {
            if !seenIDs.insert(component.id).inserted {
                return .duplicateComponentID(component.id)
            }
            if !knownNodes.contains(component.positiveTerminal) {
                return .unknownTerminalNode(componentID: component.id, nodeID: component.positiveTerminal)
            }
            if !knownNodes.contains(component.negativeTerminal) {
                return .unknownTerminalNode(componentID: component.id, nodeID: component.negativeTerminal)
            }

            if excludingComponentIDs.contains(component.id) {
                continue
            }

            switch component.kind {
            case .resistor(let ohms):
                if !ohms.isFinite {
                    return .nonFiniteInput(componentID: component.id)
                }
                if component.faultState == .nominal && ohms <= 0.0 {
                    return .nonPositiveResistance(componentID: component.id, value: ohms)
                }
            case .dcVoltageSource(let volts):
                if !volts.isFinite {
                    return .nonFiniteInput(componentID: component.id)
                }
            case .dcCurrentSource(let amperes):
                if !amperes.isFinite {
                    return .nonFiniteInput(componentID: component.id)
                }
            case .idealSwitch, .idealWire:
                break
            }
        }

        return nil
    }
}
