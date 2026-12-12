import XCTest
@testable import Circuit99Engine

final class SolverEdgeCaseTests: XCTestCase {
    private let solver = DCCircuitSolver()

    private func makeGraph(
        nodes: [String],
        ground: String = "gnd",
        components: [CircuitComponent]
    ) -> CircuitGraph {
        CircuitGraph(
            id: "edge-case",
            groundNode: NodeID(rawValue: ground),
            nodes: nodes.map { CircuitNode(id: NodeID(rawValue: $0)) },
            components: components,
            probes: [],
            presentation: CircuitPresentation(nodePositions: [:], wireSegments: [], componentLayouts: [:])
        )
    }

    func testOpenCircuitSeriesFaultRetainsPartialVoltagesAndEnergizedFlags() {
        let nSrc = NodeID(rawValue: "nSrc")
        let nBus = NodeID(rawValue: "nBus")
        let nOut = NodeID(rawValue: "nOut")
        let vs = ComponentID(rawValue: "Vs")
        let s1 = ComponentID(rawValue: "S1")
        let s2 = ComponentID(rawValue: "S2")
        let s3 = ComponentID(rawValue: "S3")

        // Floor 09 topology with S2 open-faulted
        let graph = makeGraph(
            nodes: ["gnd", "nSrc", "nBus", "nOut"],
            components: [
                CircuitComponent(id: vs, label: "Vs", positiveTerminal: nSrc, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: s1, label: "S1", positiveTerminal: nSrc, negativeTerminal: nBus, kind: .idealSwitch(isClosed: true)),
                CircuitComponent(id: s2, label: "S2", positiveTerminal: nBus, negativeTerminal: nOut, kind: .resistor(ohms: 2), faultState: .openCircuit),
                CircuitComponent(id: s3, label: "S3", positiveTerminal: nOut, negativeTerminal: .ground, kind: .resistor(ohms: 4))
            ]
        )

        guard case .openCircuit(let diag) = solver.solve(graph) else {
            return XCTFail("Expected .openCircuit diagnostics")
        }

        XCTAssertEqual(diag.openComponentIDs, [s2])
        XCTAssertEqual(diag.deEnergizedNodeIDs, [nOut])
        XCTAssertEqual(diag.partialNodeVoltages[nSrc] ?? .nan, 12.0, accuracy: 1e-10)
        XCTAssertEqual(diag.partialNodeVoltages[nBus] ?? .nan, 12.0, accuracy: 1e-10)
        XCTAssertEqual(diag.partialNodeVoltages[nOut] ?? .nan, 0.0, accuracy: 1e-10)
        XCTAssertTrue(diag.energizedComponents.contains(vs))
        XCTAssertTrue(diag.energizedComponents.contains(s1))
        XCTAssertFalse(diag.energizedComponents.contains(s2))
        XCTAssertFalse(diag.energizedComponents.contains(s3))
    }

    func testOpenSwitchLeadingToDanglingLoadReportsOpenCircuitWithoutSingularity() {
        let n1 = NodeID(rawValue: "n1")
        let n2 = NodeID(rawValue: "n2")
        let n3 = NodeID(rawValue: "n3")
        let sw = ComponentID(rawValue: "SW")
        let graph = makeGraph(
            nodes: ["gnd", "n1", "n2", "n3"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: sw, label: "SW", positiveTerminal: n1, negativeTerminal: n2, kind: .idealSwitch(isClosed: false)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n2, negativeTerminal: n3, kind: .resistor(ohms: 4))
            ]
        )

        guard case .openCircuit(let diag) = solver.solve(graph) else {
            return XCTFail("Expected .openCircuit for open switch isolating passive branch")
        }
        XCTAssertEqual(diag.openComponentIDs, [sw])
        XCTAssertEqual(diag.deEnergizedNodeIDs, [n2, n3])
        XCTAssertEqual(diag.partialNodeVoltages[n1] ?? .nan, 12.0, accuracy: 1e-10)
        XCTAssertEqual(diag.partialNodeVoltages[n2] ?? .nan, 0.0, accuracy: 1e-10)
    }

    func testParallelOpenBranchAllowsEnergizedBranchToSolveCleanly() {
        let nTop = NodeID(rawValue: "nTop")
        let nMid = NodeID(rawValue: "nMid")
        let r1 = ComponentID(rawValue: "R1")
        let sw2 = ComponentID(rawValue: "SW2")
        let r2 = ComponentID(rawValue: "R2")

        let graph = makeGraph(
            nodes: ["gnd", "nTop", "nMid"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: nTop, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: r1, label: "R1", positiveTerminal: nTop, negativeTerminal: .ground, kind: .resistor(ohms: 4)),
                CircuitComponent(id: sw2, label: "SW2", positiveTerminal: nTop, negativeTerminal: nMid, kind: .idealSwitch(isClosed: false)),
                CircuitComponent(id: r2, label: "R2", positiveTerminal: nMid, negativeTerminal: .ground, kind: .resistor(ohms: 6))
            ]
        )

        guard case .solved(let solution) = solver.solve(graph) else {
            return XCTFail("Expected solved parallel circuit with one open branch")
        }
        XCTAssertEqual(solution.branchCurrents[r1] ?? .nan, 3.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[sw2] ?? .nan, 0.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[r2] ?? .nan, 0.0, accuracy: 1e-10)
        XCTAssertTrue(solution.energizedComponents.contains(r1))
        XCTAssertFalse(solution.energizedComponents.contains(sw2))
        XCTAssertFalse(solution.energizedComponents.contains(r2))
    }

    func testShortedResistorActsAsZeroVoltLinkAndShortedSourceConflicts() {
        let n1 = NodeID(rawValue: "n1")
        let n2 = NodeID(rawValue: "n2")
        let rShort = ComponentID(rawValue: "R_short")
        let rLoad = ComponentID(rawValue: "R_load")

        let seriesShortGraph = makeGraph(
            nodes: ["gnd", "n1", "n2"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: rShort, label: "Rshort", positiveTerminal: n1, negativeTerminal: n2, kind: .resistor(ohms: 2), faultState: .shortCircuit),
                CircuitComponent(id: rLoad, label: "Rload", positiveTerminal: n2, negativeTerminal: .ground, kind: .resistor(ohms: 4))
            ]
        )

        guard case .solved(let solution) = solver.solve(seriesShortGraph) else {
            return XCTFail("Expected series short resistor to solve cleanly")
        }
        XCTAssertEqual(solution.nodeVoltages[n2] ?? .nan, 12.0, accuracy: 1e-10)
        XCTAssertEqual(solution.componentVoltageDrops[rShort] ?? .nan, 0.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[rLoad] ?? .nan, 3.0, accuracy: 1e-10)

        // Shorted resistor directly across ideal voltage source -> conflicting voltage sources
        let shortedSourceGraph = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: rShort, label: "Rshort", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4), faultState: .shortCircuit)
            ]
        )
        guard case .invalid(let error) = solver.solve(shortedSourceGraph),
              case .conflictingVoltageSources = error
        else {
            return XCTFail("Expected conflictingVoltageSources when shorting ideal source")
        }
    }

    func testConflictingAndRedundantIdealVoltageLoops() {
        let n1 = NodeID(rawValue: "n1")
        let v1 = ComponentID(rawValue: "V1")
        let v2 = ComponentID(rawValue: "V2")

        let conflictingGraph = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: v1, label: "V1", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: v2, label: "V2", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 5))
            ]
        )
        guard case .invalid(.conflictingVoltageSources(let conflictingIDs)) = solver.solve(conflictingGraph) else {
            return XCTFail("Expected conflictingVoltageSources")
        }
        XCTAssertEqual(Set(conflictingIDs), [v1, v2])

        let redundantGraph = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: v1, label: "V1", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: v2, label: "V2", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4))
            ]
        )
        guard case .invalid(.redundantIdealVoltageLoop(let redundantIDs)) = solver.solve(redundantGraph) else {
            return XCTFail("Expected redundantIdealVoltageLoop")
        }
        XCTAssertEqual(Set(redundantIDs), [v1, v2])
    }

    func testFloatingIslandAndOpenCurrentSourceCutset() {
        let n1 = NodeID(rawValue: "n1")
        let nFloatA = NodeID(rawValue: "nFloatA")
        let nFloatB = NodeID(rawValue: "nFloatB")

        let floatingIslandGraph = makeGraph(
            nodes: ["gnd", "n1", "nFloatA", "nFloatB"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4)),
                CircuitComponent(id: ComponentID(rawValue: "R_float"), label: "Rf", positiveTerminal: nFloatA, negativeTerminal: nFloatB, kind: .resistor(ohms: 6))
            ]
        )
        guard case .invalid(.floatingNode) = solver.solve(floatingIslandGraph) else {
            return XCTFail("Expected floatingNode for detached resistor pair")
        }

        let isID = ComponentID(rawValue: "Is")
        let cutsetGraph = makeGraph(
            nodes: ["gnd", "n1", "nFloatA"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4)),
                CircuitComponent(id: isID, label: "Is", positiveTerminal: .ground, negativeTerminal: nFloatA, kind: .dcCurrentSource(amperes: 2)),
                CircuitComponent(id: ComponentID(rawValue: "SW"), label: "SW", positiveTerminal: nFloatA, negativeTerminal: n1, kind: .idealSwitch(isClosed: false))
            ]
        )
        XCTAssertEqual(solver.solve(cutsetGraph), .invalid(.openCurrentSourceCutset(isID)))
    }

    func testInvalidInputsReturnTypedDiagnostics() {
        let n1 = NodeID(rawValue: "n1")
        let r1 = ComponentID(rawValue: "R1")

        // Non-positive resistance
        let zeroR = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 0))
            ]
        )
        XCTAssertEqual(solver.solve(zeroR), .invalid(.nonPositiveResistance(componentID: r1, value: 0)))

        // NaN resistance
        let nanR = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: .nan))
            ]
        )
        XCTAssertEqual(solver.solve(nanR), .invalid(.nonFiniteInput(componentID: r1)))

        // Missing ground node
        let missingGnd = makeGraph(
            nodes: ["n1"],
            components: [
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: n1, kind: .resistor(ohms: 4))
            ]
        )
        XCTAssertEqual(solver.solve(missingGnd), .invalid(.missingGroundNode))

        // Unknown terminal
        let unknownTerminal = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: NodeID(rawValue: "missing"), kind: .resistor(ohms: 4))
            ]
        )
        XCTAssertEqual(
            solver.solve(unknownTerminal),
            .invalid(.unknownTerminalNode(componentID: r1, nodeID: NodeID(rawValue: "missing")))
        )

        // Duplicate component ID
        let duplicate = makeGraph(
            nodes: ["gnd", "n1"],
            components: [
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4)),
                CircuitComponent(id: r1, label: "R1b", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4))
            ]
        )
        XCTAssertEqual(solver.solve(duplicate), .invalid(.duplicateComponentID(r1)))
    }

    func testExtremeResistanceRatiosSolveAccurately() {
        let n1 = NodeID(rawValue: "n1")
        let n2 = NodeID(rawValue: "n2")
        let rSmall = ComponentID(rawValue: "R_small")
        let rLarge = ComponentID(rawValue: "R_large")

        let graph = makeGraph(
            nodes: ["gnd", "n1", "n2"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 10)),
                CircuitComponent(id: rSmall, label: "Rs", positiveTerminal: n1, negativeTerminal: n2, kind: .resistor(ohms: 1.0)),
                CircuitComponent(id: rLarge, label: "Rl", positiveTerminal: n2, negativeTerminal: .ground, kind: .resistor(ohms: 1e7))
            ]
        )

        guard case .solved(let solution) = solver.solve(graph) else {
            return XCTFail("Expected extreme ratio divider to solve")
        }
        let expectedV2 = 10.0 * (1e7 / (1.0 + 1e7))
        XCTAssertEqual(solution.nodeVoltages[n2] ?? .nan, expectedV2, accuracy: 1e-8)
        XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8)
    }

    func testEquivalentResistanceShortAndOpenEndpoints() {
        let nA = NodeID(rawValue: "nA")
        let nB = NodeID(rawValue: "nB")

        let shorted = makeGraph(
            nodes: ["gnd", "nA", "nB"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "W"), label: "W", positiveTerminal: nA, negativeTerminal: nB, kind: .idealWire)
            ]
        )
        XCTAssertEqual(solver.equivalentResistance(in: shorted, between: nA, and: nB), .shortCircuit)

        let opened = makeGraph(
            nodes: ["gnd", "nA", "nB"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "SW"), label: "SW", positiveTerminal: nA, negativeTerminal: nB, kind: .idealSwitch(isClosed: false))
            ]
        )
        XCTAssertEqual(solver.equivalentResistance(in: opened, between: nA, and: nB), .openCircuit)
    }
}
