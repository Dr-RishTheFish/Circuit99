import Foundation

public struct ComponentOverride: Equatable, Codable, Sendable {
    public let kind: ComponentKind
    public let faultState: ComponentFaultState

    public init(kind: ComponentKind, faultState: ComponentFaultState = .nominal) {
        self.kind = kind
        self.faultState = faultState
    }
}

public struct CircuitGraph: Equatable, Codable, Sendable {
    public let id: String
    public let groundNode: NodeID
    public let nodes: [CircuitNode]
    public let components: [CircuitComponent]
    public let probes: [CircuitProbe]
    public let presentation: CircuitPresentation

    public init(
        id: String,
        groundNode: NodeID = .ground,
        nodes: [CircuitNode],
        components: [CircuitComponent],
        probes: [CircuitProbe] = [],
        presentation: CircuitPresentation
    ) {
        self.id = id
        self.groundNode = groundNode
        self.nodes = nodes
        self.components = components
        self.probes = probes
        self.presentation = presentation
    }

    public func applying(overrides: [ComponentID: ComponentOverride]) -> CircuitGraph {
        guard !overrides.isEmpty else { return self }
        let updatedComponents = components.map { component -> CircuitComponent in
            guard let override = overrides[component.id] else {
                return component
            }
            return CircuitComponent(
                id: component.id,
                label: component.label,
                positiveTerminal: component.positiveTerminal,
                negativeTerminal: component.negativeTerminal,
                kind: override.kind,
                faultState: override.faultState,
                interactionRole: component.interactionRole
            )
        }
        return CircuitGraph(
            id: id,
            groundNode: groundNode,
            nodes: nodes,
            components: updatedComponents,
            probes: probes,
            presentation: presentation
        )
    }

    public func component(id: ComponentID) -> CircuitComponent? {
        components.first { $0.id == id }
    }
}
