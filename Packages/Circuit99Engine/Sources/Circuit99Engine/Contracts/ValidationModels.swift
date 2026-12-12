import Foundation

public struct ToleranceSpec: Equatable, Codable, Sendable {
    public let absolute: Double
    public let relative: Double

    public init(absolute: Double, relative: Double) {
        self.absolute = absolute
        self.relative = relative
    }

    public func matches(actual: Double, expected: Double) -> Bool {
        guard actual.isFinite && expected.isFinite else { return false }
        let threshold = max(absolute, relative * abs(expected))
        return abs(actual - expected) <= threshold
    }
}

public enum RoundingPolicy: Equatable, Codable, Sendable {
    case exactOrTerminating
    case roundedToPlaces(Int)
}

public struct NumericalValidationSpec: Equatable, Codable, Sendable {
    public let expectedValue: Double
    public let unit: EngineeringUnit
    public let displayPrecision: Int
    public let roundingPolicy: RoundingPolicy
    public let tolerance: ToleranceSpec
    public let roundingInstruction: String?

    public init(
        expectedValue: Double,
        unit: EngineeringUnit,
        displayPrecision: Int = 2,
        roundingPolicy: RoundingPolicy = .exactOrTerminating,
        tolerance: ToleranceSpec,
        roundingInstruction: String? = nil
    ) {
        self.expectedValue = expectedValue
        self.unit = unit
        self.displayPrecision = displayPrecision
        self.roundingPolicy = roundingPolicy
        self.tolerance = tolerance
        self.roundingInstruction = roundingInstruction
    }
}

public enum PhysicalTargetCondition: Equatable, Codable, Sendable {
    case componentCurrentMagnitude(componentID: ComponentID, targetAmperes: Double, tolerance: ToleranceSpec)
    case componentDeliveredCurrent(componentID: ComponentID, targetAmperes: Double, tolerance: ToleranceSpec)
    case componentPower(componentID: ComponentID, targetWatts: Double, tolerance: ToleranceSpec)
    case nodeVoltage(nodeID: NodeID, targetVolts: Double, tolerance: ToleranceSpec)
    case componentConducting(componentID: ComponentID)
    case componentNotShorted(componentID: ComponentID)
}

public struct PhysicalValidationSpec: Equatable, Codable, Sendable {
    public let conditions: [PhysicalTargetCondition]

    public init(conditions: [PhysicalTargetCondition]) {
        self.conditions = conditions
    }
}

public enum AnswerValidationPolicy: Equatable, Codable, Sendable {
    case physicalCondition(PhysicalValidationSpec)
    case numericalAnswer(NumericalValidationSpec)
}

public enum ParsedNumericalInput: Equatable, Sendable {
    case empty
    case incomplete(String)
    case valid(Double)
    case invalid(String)
}
