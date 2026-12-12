import SwiftUI
import Circuit99Engine

/// Accessible overlay exposing >= 44x44 pt VoiceOver targets for schematic components,
/// replaceable slots, unknown `?` targets, and polarity/current cues without altering Canvas rendering.
public struct SchematicAccessibilityOverlay: View {
    private let graph: CircuitGraph
    private let plotRect: CGRect
    private let solveResult: CircuitSolveResult?
    private let isStaticAnalysis: Bool
    private let selectedSlotID: ComponentID?
    private let lockedComponentIDs: Set<ComponentID>
    private let onSelectSlot: (@MainActor (ComponentID) -> Void)?

    public init(
        graph: CircuitGraph,
        plotRect: CGRect,
        solveResult: CircuitSolveResult? = nil,
        isStaticAnalysis: Bool = false,
        selectedSlotID: ComponentID? = nil,
        lockedComponentIDs: Set<ComponentID> = [],
        onSelectSlot: (@MainActor (ComponentID) -> Void)? = nil
    ) {
        self.graph = graph
        self.plotRect = plotRect
        self.solveResult = solveResult
        self.isStaticAnalysis = isStaticAnalysis
        self.selectedSlotID = selectedSlotID
        self.lockedComponentIDs = lockedComponentIDs
        self.onSelectSlot = onSelectSlot
    }

    public var body: some View {
        ZStack {
            componentElements
            annotationElements
        }
    }

    @ViewBuilder
    private var componentElements: some View {
        ForEach(graph.components) { component in
            if let layout = graph.presentation.componentLayouts[component.id],
               shouldExposeComponent(component, layout: layout) {
                let point = SchematicSymbolRenderer.project(layout.center, in: plotRect)
                let state = SchematicSymbolRenderer.componentState(
                    for: component,
                    solveResult: solveResult,
                    isStaticAnalysis: isStaticAnalysis,
                    lockedComponentIDs: lockedComponentIDs
                )
                let isLocked = lockedComponentIDs.contains(component.id)
                let label = accessibilityLabel(for: component, layout: layout, state: state, isLocked: isLocked)

                if case .replaceableSlot = component.interactionRole,
                   !isLocked,
                   let onSelectSlot {
                    Button {
                        onSelectSlot(component.id)
                    } label: {
                        Color.clear
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(point)
                    .zIndex(selectedSlotID == component.id ? 2 : 1)
                    .accessibilityLabel(label)
                    .accessibilityValue(selectedSlotID == component.id ? "Selected" : "Available slot")
                    .accessibilityHint("Double tap to select component slot")
                    .accessibilityAddTraits(selectedSlotID == component.id ? .isSelected : [])
                    .accessibilityIdentifier("schematic.slot.\(component.id.rawValue)")
                } else {
                    let isSlot = {
                        if case .replaceableSlot = component.interactionRole { return true }
                        return false
                    }()

                    Color.clear
                        .frame(
                            width: ThemeTokens.minimumTouchTarget,
                            height: ThemeTokens.minimumTouchTarget
                        )
                        .position(point)
                        .allowsHitTesting(false)
                        .accessibilityElement()
                        .accessibilityLabel(label)
                        .accessibilityValue(isLocked ? "Locked" : "")
                        .accessibilityIdentifier(
                            isSlot
                                ? "schematic.slot.\(component.id.rawValue)"
                                : "schematic.component.\(component.id.rawValue)"
                        )
                }
            }
        }
    }

    @ViewBuilder
    private var annotationElements: some View {
        ForEach(graph.presentation.annotations) { annotation in
            let point = SchematicSymbolRenderer.project(annotation.position, in: plotRect)
            if let label = annotationAccessibilityLabel(annotation) {
                Color.clear
                    .frame(
                        width: ThemeTokens.minimumTouchTarget,
                        height: ThemeTokens.minimumTouchTarget
                    )
                    .position(point)
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("schematic.annotation.\(annotation.id)")
            }
        }
    }

    private func shouldExposeComponent(
        _ component: CircuitComponent,
        layout: ComponentLayout
    ) -> Bool {
        component.kind != .idealWire
            || layout.showUnknownBadge
            || layout.showCurrentArrow
            || layout.displayValueOverride != nil
    }

    private func accessibilityLabel(
        for component: CircuitComponent,
        layout: ComponentLayout,
        state: SchematicElementState,
        isLocked: Bool
    ) -> String {
        var parts: [String] = []

        if let override = layout.displayValueOverride {
            parts.append(override)
        } else {
            let name = component.label.isEmpty ? component.id.rawValue : component.label
            if layout.showUnknownBadge {
                parts.append("\(name), unknown target")
            } else if layout.hideNominalValue {
                parts.append(name)
            } else {
                switch component.kind {
                case .resistor(let ohms):
                    parts.append("Resistor \(name), \(SchematicSymbolRenderer.formatScalar(ohms)) \(EngineeringUnit.ohm.accessibilityName)")
                case .dcVoltageSource(let volts):
                    parts.append("Direct current voltage source \(name), \(SchematicSymbolRenderer.formatScalar(volts)) \(EngineeringUnit.volt.accessibilityName)")
                case .dcCurrentSource(let amperes):
                    parts.append("Direct current source \(name), \(SchematicSymbolRenderer.formatScalar(amperes)) \(EngineeringUnit.ampere.accessibilityName)")
                case .idealSwitch(let isClosed):
                    parts.append("Switch \(name), \(isClosed ? "closed" : "open")")
                case .idealWire:
                    parts.append(name)
                }
            }
        }

        if layout.showCurrentArrow {
            parts.append(currentArrowDescription(for: component, layout: layout))
        }

        if layout.showPolarityMarkers {
            parts.append("polarity marked")
        }

        if !isStaticAnalysis {
            switch state {
            case .energized:
                parts.append("energized")
            case .inactive:
                parts.append("inactive")
            case .staticNominal:
                break
            }
        }

        if isLocked {
            parts.append("locked")
        }

        return parts.joined(separator: ", ")
    }

    private func currentArrowDescription(
        for component: CircuitComponent,
        layout: ComponentLayout
    ) -> String {
        guard let posPt = graph.presentation.nodePositions[component.positiveTerminal],
              let negPt = graph.presentation.nodePositions[component.negativeTerminal]
        else {
            return "current arrow marked"
        }

        let start = layout.currentArrowDirection == .reverse ? negPt : posPt
        let end = layout.currentArrowDirection == .reverse ? posPt : negPt
        let dx = end.x - start.x
        let dy = end.y - start.y

        if abs(dx) >= abs(dy) {
            return dx >= 0 ? "arrow pointing right" : "arrow pointing left"
        } else {
            return dy >= 0 ? "arrow pointing down" : "arrow pointing up"
        }
    }

    private func annotationAccessibilityLabel(_ annotation: SchematicAnnotation) -> String? {
        switch annotation.style {
        case .targetBadge:
            return "Unknown target \(annotation.text)"
        case .polarityPlus:
            return "Polarity positive"
        case .polarityMinus:
            return "Polarity negative"
        case .nodeLabel:
            return annotation.text.isEmpty ? nil : annotation.text
        }
    }
}
