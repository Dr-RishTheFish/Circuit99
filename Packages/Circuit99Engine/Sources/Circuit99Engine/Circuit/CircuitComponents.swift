import Foundation

public struct NodeID: Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let ground = NodeID(rawValue: "gnd")
}

public struct ComponentID: Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public enum EngineeringUnit: String, Codable, Sendable, CaseIterable {
    case ohm = "Ω"
    case volt = "V"
    case ampere = "A"
    case watt = "W"

    public var accessibilityName: String {
        switch self {
        case .ohm: "ohms"
        case .volt: "volts"
        case .ampere: "amperes"
        case .watt: "watts"
        }
    }
}

public struct SliderParameterSpec: Equatable, Codable, Sendable {
    public let label: String
    public let minValue: Double
    public let maxValue: Double
    public let step: Double
    public let initialValue: Double
    public let unit: EngineeringUnit

    public init(
        label: String,
        minValue: Double,
        maxValue: Double,
        step: Double,
        initialValue: Double,
        unit: EngineeringUnit
    ) {
        self.label = label
        self.minValue = minValue
        self.maxValue = maxValue
        self.step = step
        self.initialValue = initialValue
        self.unit = unit
    }
}

public struct SlotPartOption: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let label: String
    public let kind: ComponentKind
    public let faultState: ComponentFaultState

    public init(
        id: String,
        label: String,
        kind: ComponentKind,
        faultState: ComponentFaultState = .nominal
    ) {
        self.id = id
        self.label = label
        self.kind = kind
        self.faultState = faultState
    }
}

public struct SlotSpec: Equatable, Codable, Sendable {
    public let slotLabel: String
    public let availableOptions: [SlotPartOption]

    public init(slotLabel: String, availableOptions: [SlotPartOption]) {
        self.slotLabel = slotLabel
        self.availableOptions = availableOptions
    }
}

public enum ComponentKind: Equatable, Codable, Sendable {
    case resistor(ohms: Double)
    case dcVoltageSource(volts: Double)
    case dcCurrentSource(amperes: Double)
    case idealSwitch(isClosed: Bool)
    case idealWire
}

public enum ComponentFaultState: Equatable, Codable, Sendable {
    case nominal
    case openCircuit
    case shortCircuit
}

public enum ComponentInteractionRole: Equatable, Codable, Sendable {
    case fixed
    case slider(SliderParameterSpec)
    case replaceableSlot(SlotSpec)
}

public struct CircuitNode: Identifiable, Equatable, Codable, Sendable {
    public let id: NodeID
    public let label: String?

    public init(id: NodeID, label: String? = nil) {
        self.id = id
        self.label = label
    }
}

public struct CircuitComponent: Identifiable, Equatable, Codable, Sendable {
    public let id: ComponentID
    public let label: String
    public let positiveTerminal: NodeID
    public let negativeTerminal: NodeID
    public let kind: ComponentKind
    public let faultState: ComponentFaultState
    public let interactionRole: ComponentInteractionRole

    public init(
        id: ComponentID,
        label: String,
        positiveTerminal: NodeID,
        negativeTerminal: NodeID,
        kind: ComponentKind,
        faultState: ComponentFaultState = .nominal,
        interactionRole: ComponentInteractionRole = .fixed
    ) {
        self.id = id
        self.label = label
        self.positiveTerminal = positiveTerminal
        self.negativeTerminal = negativeTerminal
        self.kind = kind
        self.faultState = faultState
        self.interactionRole = interactionRole
    }
}

public enum CircuitProbeKind: Equatable, Codable, Sendable {
    case nodeVoltage(node: NodeID, reference: NodeID?)
    case componentCurrent(componentID: ComponentID)
    case componentDeliveredCurrent(componentID: ComponentID)
    case componentVoltageDrop(componentID: ComponentID)
    case componentPower(componentID: ComponentID)
    case equivalentResistance(nodeA: NodeID, nodeB: NodeID)
}

public struct CircuitProbe: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let label: String
    public let unit: EngineeringUnit
    public let kind: CircuitProbeKind
    public let displayPrecision: Int
    public let showLiveInPreview: Bool

    public init(
        id: String,
        label: String,
        unit: EngineeringUnit,
        kind: CircuitProbeKind,
        displayPrecision: Int = 2,
        showLiveInPreview: Bool = true
    ) {
        self.id = id
        self.label = label
        self.unit = unit
        self.kind = kind
        self.displayPrecision = displayPrecision
        self.showLiveInPreview = showLiveInPreview
    }
}
