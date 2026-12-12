import XCTest
@testable import Circuit99Engine

final class ValidationPolicyTests: XCTestCase {
    func testNumericalInputParserHandlesEmptyIncompleteValidAndInvalidInputs() {
        XCTAssertEqual(NumericalInputParser.parse(""), .empty)
        XCTAssertEqual(NumericalInputParser.parse("   "), .empty)

        XCTAssertEqual(NumericalInputParser.parse("-"), .incomplete("-"))
        XCTAssertEqual(NumericalInputParser.parse("+"), .incomplete("+"))
        XCTAssertEqual(NumericalInputParser.parse("."), .incomplete("."))
        XCTAssertEqual(NumericalInputParser.parse("-."), .incomplete("-."))
        XCTAssertEqual(NumericalInputParser.parse("12."), .incomplete("12."))

        XCTAssertEqual(NumericalInputParser.parse("-0"), .valid(0.0))
        XCTAssertEqual(NumericalInputParser.parse("004"), .valid(4.0))
        XCTAssertEqual(NumericalInputParser.parse(".5"), .valid(0.5))
        XCTAssertEqual(NumericalInputParser.parse("3.50"), .valid(3.5))
        XCTAssertEqual(NumericalInputParser.parse("-3.00"), .valid(-3.0))

        // Check duplicate dots and misplaced signs
        if case .invalid = NumericalInputParser.parse("1.2.3") { } else { XCTFail("Expected invalid for duplicate dot") }
        if case .invalid = NumericalInputParser.parse("12-3") { } else { XCTFail("Expected invalid for misplaced minus") }
        if case .invalid = NumericalInputParser.parse("12a") { } else { XCTFail("Expected invalid for non-digit") }
        if case .invalid = NumericalInputParser.parse("12345678901") { } else { XCTFail("Expected invalid for digit overflow") }
    }

    func testNumericalInputBufferHelpersPreventDuplicatesAndCleanSigns() {
        var buffer = ""
        buffer = NumericalInputParser.appendingDecimalPoint(to: buffer)
        XCTAssertEqual(buffer, "0.")
        buffer = NumericalInputParser.appendingDecimalPoint(to: buffer)
        XCTAssertEqual(buffer, "0.") // duplicate decimal point blocked
        buffer = NumericalInputParser.appendingDigit("5", to: buffer)
        XCTAssertEqual(buffer, "0.5")
        buffer = NumericalInputParser.togglingSign(of: buffer)
        XCTAssertEqual(buffer, "-0.5")
        buffer = NumericalInputParser.togglingSign(of: buffer)
        XCTAssertEqual(buffer, "0.5")
        buffer = NumericalInputParser.deletingLastCharacter(from: buffer)
        XCTAssertEqual(buffer, "0.")
    }

    func testEngineeringFormattersNormalizeZeroAndFormatPrecision() {
        XCTAssertEqual(EngineeringFormatter.fixed(3.0, precision: 2), "3.00")
        XCTAssertEqual(EngineeringFormatter.fixed(-0.0001, precision: 2), "0.00")
        XCTAssertEqual(EngineeringFormatter.fixed(-3.0, precision: 2), "-3.00")

        XCTAssertEqual(EngineeringFormatter.compact(4.0), "4")
        XCTAssertEqual(EngineeringFormatter.compact(2.5), "2.5")
        XCTAssertEqual(EngineeringFormatter.compact(-0.0), "0")

        XCTAssertEqual(EngineeringFormatter.measurement(3.0, unit: .ampere, precision: 2), "3.00 A")
        XCTAssertEqual(EngineeringFormatter.compactMeasurement(4.0, unit: .ohm), "4 Ω")

        XCTAssertEqual(EngineeringFormatter.elapsedTimer(0), "00:00")
        XCTAssertEqual(EngineeringFormatter.elapsedTimer(24.9), "00:24")
        XCTAssertEqual(EngineeringFormatter.elapsedTimer(125.2), "02:05")
    }

    func testToleranceAndNumericalValidationSpecs() {
        let zeroCurrentSpec = NumericalValidationSpec(
            expectedValue: 0.0,
            unit: .ampere,
            displayPrecision: 2,
            tolerance: ToleranceSpec(absolute: 0.005, relative: 0.005)
        )
        XCTAssertTrue(DCChallengeEngine.matchesNumericalSpec(0.0, spec: zeroCurrentSpec))
        XCTAssertTrue(DCChallengeEngine.matchesNumericalSpec(-0.0, spec: zeroCurrentSpec))
        XCTAssertTrue(DCChallengeEngine.matchesNumericalSpec(0.004, spec: zeroCurrentSpec))
        XCTAssertFalse(DCChallengeEngine.matchesNumericalSpec(0.02, spec: zeroCurrentSpec))

        let highResistanceSpec = NumericalValidationSpec(
            expectedValue: 45.0,
            unit: .ohm,
            tolerance: ToleranceSpec(absolute: 0.005, relative: 0.005)
        )
        XCTAssertTrue(DCChallengeEngine.matchesNumericalSpec(45.2, spec: highResistanceSpec))
        XCTAssertFalse(DCChallengeEngine.matchesNumericalSpec(45.5, spec: highResistanceSpec))

        // Empty / incomplete numeric input returns format prompt that does NOT count as attempt
        if case .feedback(let fb) = DCChallengeEngine.validateNumericalInput("", spec: zeroCurrentSpec) {
            XCTAssertFalse(fb.countsAsAttempt)
            XCTAssertEqual(fb.severity, .formatPrompt)
        } else {
            XCTFail("Expected format prompt for empty input")
        }

        if case .feedback(let fb) = DCChallengeEngine.validateNumericalInput("-", spec: zeroCurrentSpec) {
            XCTAssertFalse(fb.countsAsAttempt)
            XCTAssertEqual(fb.severity, .formatPrompt)
        } else {
            XCTFail("Expected format prompt for '-'")
        }
    }

    func testPhysicalValidationSpecChecksAllConditionVariants() {
        let n1 = NodeID(rawValue: "n1")
        let vs = ComponentID(rawValue: "Vs")
        let r1 = ComponentID(rawValue: "R1")
        let graph = CircuitGraph(
            id: "phys",
            groundNode: .ground,
            nodes: [CircuitNode(id: .ground), CircuitNode(id: n1)],
            components: [
                CircuitComponent(id: vs, label: "Vs", positiveTerminal: n1, negativeTerminal: .ground, kind: .dcVoltageSource(volts: 12)),
                CircuitComponent(id: r1, label: "R1", positiveTerminal: n1, negativeTerminal: .ground, kind: .resistor(ohms: 4))
            ],
            probes: [],
            presentation: CircuitPresentation(nodePositions: [:], wireSegments: [], componentLayouts: [:])
        )
        guard case .solved(let solution) = DCCircuitSolver().solve(graph) else {
            return XCTFail("Expected solved")
        }

        let spec = PhysicalValidationSpec(conditions: [
            .componentCurrentMagnitude(componentID: r1, targetAmperes: 3.0, tolerance: ToleranceSpec(absolute: 0.01, relative: 0.005)),
            .componentDeliveredCurrent(componentID: vs, targetAmperes: 3.0, tolerance: ToleranceSpec(absolute: 0.01, relative: 0.005)),
            .componentPower(componentID: r1, targetWatts: 36.0, tolerance: ToleranceSpec(absolute: 0.1, relative: 0.005)),
            .nodeVoltage(nodeID: n1, targetVolts: 12.0, tolerance: ToleranceSpec(absolute: 0.01, relative: 0.005)),
            .componentConducting(componentID: r1),
            .componentNotShorted(componentID: r1)
        ])
        XCTAssertTrue(DCChallengeEngine.validatePhysicalSpec(spec, solution: solution))
    }
}
