import XCTest
@testable import Circuit99Engine

final class DCCircuitSolverTests: XCTestCase {
    private let solver = DCCircuitSolver()

    private func makeGraph(
        nodes: [String],
        components: [CircuitComponent],
        presentation: CircuitPresentation? = nil
    ) -> CircuitGraph {
        let circuitNodes = nodes.map { CircuitNode(id: NodeID(rawValue: $0)) }
        let defaultPresentation = presentation ?? CircuitPresentation(
            nodePositions: [:],
            wireSegments: [],
            componentLayouts: [:]
        )
        return CircuitGraph(
            id: "test-circuit",
            groundNode: .ground,
            nodes: circuitNodes,
            components: components,
            probes: [],
            presentation: defaultPresentation
        )
    }

    private func assertPowerBalanced(_ solution: CircuitSolution, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(solution.powerBalanceResidual, 1e-8, file: file, line: line)
        XCTAssertEqual(solution.totalSuppliedPower, solution.totalDissipatedPower, accuracy: 1e-8, file: file, line: line)
    }

    func testSingleLoopOhmsLawAcrossAnalyticalReferenceCases() {
        let voltages = [5.0, 12.0, 24.0]
        let resistances = [2.0, 4.0, 8.0]

        for v in voltages {
            for r in resistances {
                let nTop = NodeID(rawValue: "nTop")
                let vs = ComponentID(rawValue: "Vs")
                let r1 = ComponentID(rawValue: "R1")
                let graph = makeGraph(
                    nodes: ["gnd", "nTop"],
                    components: [
                        CircuitComponent(id: vs, label: "Vs", positiveTerminal: nTop, negativeTerminal: .ground, kind: .dcVoltageSource(volts: v)),
                        CircuitComponent(id: r1, label: "R1", positiveTerminal: nTop, negativeTerminal: .ground, kind: .resistor(ohms: r))
                    ]
                )

                guard case .solved(let solution) = solver.solve(graph) else {
                    return XCTFail("Expected solved for V=\(v), R=\(r)")
                }

                let expectedI = v / r
                let expectedP = (v * v) / r

                XCTAssertEqual(solution.nodeVoltages[nTop] ?? .nan, v, accuracy: 1e-10)
                XCTAssertEqual(solution.branchCurrents[r1] ?? .nan, expectedI, accuracy: 1e-10)
                XCTAssertEqual(solution.branchCurrents[vs] ?? .nan, -expectedI, accuracy: 1e-10)
                XCTAssertEqual(solution.deliveredCurrents[vs] ?? .nan, expectedI, accuracy: 1e-10)
                XCTAssertEqual(solution.componentPowers[r1] ?? .nan, expectedP, accuracy: 1e-9)
                XCTAssertEqual(solution.componentPowers[vs] ?? .nan, -expectedP, accuracy: 1e-9)
                assertPowerBalanced(solution)
            }
        }
    }

    func testSeriesResistorChainMatchesClosedFormEquations() {
        let v = 24.0
        let resistances = [2.0, 4.0, 6.0, 12.0] // Sum = 24 ohm, I = 1 A
        let rTotal = resistances.reduce(0, +)
        let expectedI = v / rTotal

        let nodeNames = ["gnd", "n1", "n2", "n3", "n4"]
        let vs = ComponentID(rawValue: "Vs")
        var components: [CircuitComponent] = [
            CircuitComponent(id: vs, label: "Vs", positiveTerminal: NodeID(rawValue: "n1"), negativeTerminal: .ground, kind: .dcVoltageSource(volts: v))
        ]
        for (idx, r) in resistances.enumerated() {
            let pos = NodeID(rawValue: "n\(idx + 1)")
            let neg = idx == resistances.count - 1 ? NodeID.ground : NodeID(rawValue: "n\(idx + 2)")
            components.append(
                CircuitComponent(id: ComponentID(rawValue: "R\(idx + 1)"), label: "R\(idx + 1)", positiveTerminal: pos, negativeTerminal: neg, kind: .resistor(ohms: r))
            )
        }

        let graph = makeGraph(nodes: nodeNames, components: components)
        guard case .solved(let solution) = solver.solve(graph) else {
            return XCTFail("Expected solved series circuit")
        }

        for (idx, r) in resistances.enumerated() {
            let id = ComponentID(rawValue: "R\(idx + 1)")
            XCTAssertEqual(solution.branchCurrents[id] ?? .nan, expectedI, accuracy: 1e-10)
            XCTAssertEqual(solution.componentVoltageDrops[id] ?? .nan, expectedI * r, accuracy: 1e-10)
            XCTAssertEqual(solution.componentPowers[id] ?? .nan, expectedI * expectedI * r, accuracy: 1e-9)
        }
        assertPowerBalanced(solution)

        let req = EquivalentResistanceAnalyzer.loadEquivalentResistance(
            in: graph,
            between: NodeID(rawValue: "n1"),
            and: .ground
        )
        guard case .value(let ohms) = req else {
            return XCTFail("Expected R_eq value, got \(req)")
        }
        XCTAssertEqual(ohms, rTotal, accuracy: 1e-10)
    }

    func testParallelResistorsMatchClosedFormEquations() {
        let v = 12.0
        let resistances = [3.0, 6.0, 12.0, 12.0] // Sum(1/R) = 1/3 + 1/6 + 1/12 + 1/12 = 2/3 => Req = 1.5
        let expectedReq = 1.0 / resistances.map { 1.0 / $0 }.reduce(0, +)
        let nTop = NodeID(rawValue: "nTop")
        let vs = ComponentID(rawValue: "Vs")

        var components: [CircuitComponent] = [
            CircuitComponent(id: vs, label: "Vs", positiveTerminal: nTop, negativeTerminal: .ground, kind: .dcVoltageSource(volts: v))
        ]
        for (idx, r) in resistances.enumerated() {
            components.append(
                CircuitComponent(
                    id: ComponentID(rawValue: "R\(idx + 1)"),
                    label: "R\(idx + 1)",
                    positiveTerminal: nTop,
                    negativeTerminal: .ground,
                    kind: .resistor(ohms: r)
                )
            )
        }

        let graph = makeGraph(nodes: ["gnd", "nTop"], components: components)
        guard case .solved(let solution) = solver.solve(graph) else {
            return XCTFail("Expected solved parallel circuit")
        }

        let expectedTotalI = v / expectedReq
        XCTAssertEqual(solution.deliveredCurrents[vs] ?? .nan, expectedTotalI, accuracy: 1e-10)
        for (idx, r) in resistances.enumerated() {
            let id = ComponentID(rawValue: "R\(idx + 1)")
            XCTAssertEqual(solution.branchCurrents[id] ?? .nan, v / r, accuracy: 1e-10)
        }
        assertPowerBalanced(solution)

        let req = EquivalentResistanceAnalyzer.loadEquivalentResistance(in: graph, between: nTop, and: .ground)
        guard case .value(let ohms) = req else {
            return XCTFail("Expected R_eq value, got \(req)")
        }
        XCTAssertEqual(ohms, expectedReq, accuracy: 1e-10)
    }

    func testBalancedAndUnbalancedWheatstoneBridgeAgainstClosedFormNodalEquations() {
        func verifyBridge(r1: Double, r2: Double, r3: Double, r4: Double, r5: Double, vsVolts: Double, expectBalanced: Bool) {
            let nTop = NodeID(rawValue: "nTop")
            let nLeft = NodeID(rawValue: "nLeft")
            let nRight = NodeID(rawValue: "nRight")

            let vsID = ComponentID(rawValue: "Vs")
            let c1 = ComponentID(rawValue: "R1")
            let c2 = ComponentID(rawValue: "R2")
            let c3 = ComponentID(rawValue: "R3")
            let c4 = ComponentID(rawValue: "R4")
            let c5 = ComponentID(rawValue: "R5")

            let graph = makeGraph(
                nodes: ["gnd", "nTop", "nLeft", "nRight"],
                components: [
                    CircuitComponent(id: vsID, label: "Vs", positiveTerminal: nTop, negativeTerminal: .ground, kind: .dcVoltageSource(volts: vsVolts)),
                    CircuitComponent(id: c1, label: "R1", positiveTerminal: nTop, negativeTerminal: nLeft, kind: .resistor(ohms: r1)),
                    CircuitComponent(id: c2, label: "R2", positiveTerminal: nLeft, negativeTerminal: .ground, kind: .resistor(ohms: r2)),
                    CircuitComponent(id: c3, label: "R3", positiveTerminal: nTop, negativeTerminal: nRight, kind: .resistor(ohms: r3)),
                    CircuitComponent(id: c4, label: "R4", positiveTerminal: nRight, negativeTerminal: .ground, kind: .resistor(ohms: r4)),
                    CircuitComponent(id: c5, label: "R5", positiveTerminal: nLeft, negativeTerminal: nRight, kind: .resistor(ohms: r5))
                ]
            )

            // Independent closed-form analytical nodal solution for Wheatstone bridge:
            let g1 = 1.0 / r1
            let g2 = 1.0 / r2
            let g3 = 1.0 / r3
            let g4 = 1.0 / r4
            let g5 = 1.0 / r5
            let det = (g1 + g2 + g5) * (g3 + g4 + g5) - g5 * g5
            let expectedVLeft = vsVolts * (g1 * (g3 + g4 + g5) + g3 * g5) / det
            let expectedVRight = vsVolts * (g3 * (g1 + g2 + g5) + g1 * g5) / det
            let expectedI5 = (expectedVLeft - expectedVRight) / r5
            let expectedITotal = (vsVolts - expectedVLeft) * g1 + (vsVolts - expectedVRight) * g3
            let expectedReq = vsVolts / expectedITotal

            guard case .solved(let solution) = solver.solve(graph) else {
                return XCTFail("Expected solved Wheatstone bridge")
            }

            XCTAssertEqual(solution.nodeVoltages[nLeft] ?? .nan, expectedVLeft, accuracy: 1e-10)
            XCTAssertEqual(solution.nodeVoltages[nRight] ?? .nan, expectedVRight, accuracy: 1e-10)
            XCTAssertEqual(solution.branchCurrents[c5] ?? .nan, expectedI5, accuracy: 1e-10)
            XCTAssertEqual(solution.deliveredCurrents[vsID] ?? .nan, expectedITotal, accuracy: 1e-10)
            if expectBalanced {
                XCTAssertEqual(solution.branchCurrents[c5] ?? .nan, 0.0, accuracy: 1e-12)
            }
            assertPowerBalanced(solution)

            let req = EquivalentResistanceAnalyzer.loadEquivalentResistance(in: graph, between: nTop, and: .ground)
            guard case .value(let ohms) = req else {
                return XCTFail("Expected finite Req for bridge, got \(req)")
            }
            XCTAssertEqual(ohms, expectedReq, accuracy: 1e-9)
        }

        // Balanced bridge: R1*R4 = R2*R3 (2*12 = 4*6)
        verifyBridge(r1: 2, r2: 4, r3: 6, r4: 12, r5: 5, vsVolts: 18, expectBalanced: true)
        // Unbalanced bridge: non-series-parallel ratios
        verifyBridge(r1: 3, r2: 6, r3: 10, r4: 4, r5: 8, vsVolts: 20, expectBalanced: false)
    }

    func testMultiSourceSuperpositionAndMixedCurrentVoltageCircuit() {
        // Two-source T-network: Vs1 = 12V (n1->gnd), Vs2 = 6V (n2->gnd),
        // R1 = 4 (n1->nMid), R2 = 6 (n2->nMid), R3 = 12 (nMid->gnd)
        let n1 = NodeID(rawValue: "n1")
        let n2 = NodeID(rawValue: "n2")
        let nMid = NodeID(rawValue: "nMid")
        let graph = makeGraph(
            nodes: ["gnd", "n1", "n2", "nMid"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs1"), label: "Vs1", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: ComponentID(rawValue: "Vs2"), label: "Vs2", positiveTerminal: n2, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 6)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n1, negativeTerminal: nMid, kind: .resistor(ohms: 4)),
                CircuitComponent(id: ComponentID(rawValue: "R2"), label: "R2", positiveTerminal: n2, negativeTerminal: nMid, kind: .resistor(ohms: 6)),
                CircuitComponent(id: ComponentID(rawValue: "R3"), label: "R3", positiveTerminal: nMid, negativeTerminal: .ground, kind: .resistor(ohms: 12))
            ]
        )

        // Analytical superposition: vMid = (12/4 + 6/6) / (1/4 + 1/6 + 1/12) = 4 / 0.5 = 8 V
        guard case .solved(let solution) = solver.solve(graph) else {
            return XCTFail("Expected multi-source circuit to solve")
        }
        XCTAssertEqual(solution.nodeVoltages[nMid] ?? .nan, 8.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[ComponentID(rawValue: "R1")] ?? .nan, 1.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[ComponentID(rawValue: "R2")] ?? .nan, -1.0 / 3.0, accuracy: 1e-10)
        XCTAssertEqual(solution.branchCurrents[ComponentID(rawValue: "R3")] ?? .nan, 2.0 / 3.0, accuracy: 1e-10)
        assertPowerBalanced(solution)

        // Mixed voltage + current source: Vs = 10 V (n1->gnd), R1 = 5 (n1->n2), R2 = 5 (n2->gnd), Is = 4 A (gnd -> n2)
        let mixedGraph = makeGraph(
            nodes: ["gnd", "n1", "n2"],
            components: [
                CircuitComponent(id: ComponentID(rawValue: "Vs"), label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 10)),
                CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: n1, negativeTerminal: n2, kind: .resistor(ohms: 5)),
                CircuitComponent(id: ComponentID(rawValue: "R2"), label: "R2", positiveTerminal: n2, negativeTerminal: .ground, kind: .resistor(ohms: 5)),
                CircuitComponent(id: ComponentID(rawValue: "Is"), label: "Is", positiveTerminal: .ground, negativeTerminal: n2, kind: .dcCurrentSource(amperes: 4))
            ]
        )
        // Analytical: (v2 - 10)/5 + v2/5 = 4 => 0.4*v2 = 6 => v2 = 15 V
        guard case .solved(let mixedSolution) = solver.solve(mixedGraph) else {
            return XCTFail("Expected mixed voltage/current source circuit to solve")
        }
        XCTAssertEqual(mixedSolution.nodeVoltages[n2] ?? .nan, 15.0, accuracy: 1e-10)
        XCTAssertEqual(mixedSolution.branchCurrents[ComponentID(rawValue: "R1")] ?? .nan, -1.0, accuracy: 1e-10)
        XCTAssertEqual(mixedSolution.branchCurrents[ComponentID(rawValue: "R2")] ?? .nan, 3.0, accuracy: 1e-10)
        assertPowerBalanced(mixedSolution)

        // Thevenin equivalent resistance looking into n2 -> gnd (Vs shorted, Is open): R1 || R2 = 5 || 5 = 2.5 ohm
        let theveninReq = solver.equivalentResistance(in: mixedGraph, between: n2, and: .ground)
        guard case .value(let reqOhms) = theveninReq else {
            return XCTFail("Expected Thevenin Req, got \(theveninReq)")
        }
        XCTAssertEqual(reqOhms, 2.5, accuracy: 1e-10)
    }

    func testLadderEquivalentResistanceAndPresentationInvariance() {
        // Two-stage ladder between nIn and gnd:
        // R1=4 (nIn->n1), R2=6 (n1->gnd), R3=3 (n1->n2), R4=6 (n2->gnd)
        // Right side: R3+R4 = 9; 9 || 6 = 3.6; total = 4 + 3.6 = 7.6 ohm
        let nIn = NodeID(rawValue: "nIn")
        let n1 = NodeID(rawValue: "n1")
        let n2 = NodeID(rawValue: "n2")
        let comps = [
            CircuitComponent(id: ComponentID(rawValue: "R1"), label: "R1", positiveTerminal: nIn, negativeTerminal: n1, kind: .resistor(ohms: 4)),
            CircuitComponent(id: ComponentID(rawValue: "R2"), label: "R2", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 6)),
            CircuitComponent(id: ComponentID(rawValue: "R3"), label: "R3", positiveTerminal: n1, negativeTerminal: n2, kind: .resistor(ohms: 3)),
            CircuitComponent(id: ComponentID(rawValue: "R4"), label: "R4", positiveTerminal: n2, negativeTerminal: .ground, kind: .resistor(ohms: 6))
        ]
        let g1 = makeGraph(nodes: ["gnd", "nIn", "n1", "n2"], components: comps)
        let g2 = makeGraph(
            nodes: ["gnd", "nIn", "n1", "n2"],
            components: comps,
            presentation: CircuitPresentation(
                nodePositions: [nIn: SchematicPoint(x: 0.9, y: 0.1)],
                wireSegments: [WireSegment(id: "w", points: [SchematicPoint(x: 0, y: 0), SchematicPoint(x: 1, y: 1)])],
                componentLayouts: [:]
            )
        )

        let res1 = solver.equivalentResistance(in: g1, between: nIn, and: .ground)
        let res2 = solver.equivalentResistance(in: g2, between: nIn, and: .ground)
        guard case .value(let ohms1) = res1, case .value(let ohms2) = res2 else {
            return XCTFail("Expected finite Req")
        }
        XCTAssertEqual(ohms1, 7.6, accuracy: 1e-10)
        XCTAssertEqual(ohms1, ohms2, accuracy: 1e-14)
    }
}
