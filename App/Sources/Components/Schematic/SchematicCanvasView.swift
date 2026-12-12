import SwiftUI
import Circuit99Engine

/// Vector schematic canvas powered directly by `CircuitGraph`, `CircuitPresentation`, and `CircuitSolveResult`.
public struct SchematicCanvasView: View {
    private let graph: CircuitGraph
    private let solveResult: CircuitSolveResult?
    private let isStaticAnalysis: Bool
    private let selectedSlotID: ComponentID?
    private let lockedComponentIDs: Set<ComponentID>
    private let reduceMotion: Bool
    private let onSelectComponent: (@MainActor (ComponentID) -> Void)?

    public init(
        graph: CircuitGraph,
        solveResult: CircuitSolveResult? = nil,
        isStaticAnalysis: Bool = false,
        selectedSlotID: ComponentID? = nil,
        lockedComponentIDs: Set<ComponentID> = [],
        reduceMotion: Bool = false,
        onSelectComponent: (@MainActor (ComponentID) -> Void)? = nil
    ) {
        self.graph = graph
        self.solveResult = solveResult
        self.isStaticAnalysis = isStaticAnalysis
        self.selectedSlotID = selectedSlotID
        self.lockedComponentIDs = lockedComponentIDs
        self.reduceMotion = reduceMotion
        self.onSelectComponent = onSelectComponent
    }

    public init(
        graph: CircuitGraph,
        solution: CircuitSolution?,
        isStaticAnalysis: Bool = false,
        selectedSlotID: ComponentID? = nil,
        lockedComponentIDs: Set<ComponentID> = [],
        reduceMotion: Bool = false,
        onSelectComponent: (@MainActor (ComponentID) -> Void)? = nil
    ) {
        self.init(
            graph: graph,
            solveResult: solution.map { .solved($0) },
            isStaticAnalysis: isStaticAnalysis,
            selectedSlotID: selectedSlotID,
            lockedComponentIDs: lockedComponentIDs,
            reduceMotion: reduceMotion,
            onSelectComponent: onSelectComponent
        )
    }

    public var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let rect = SchematicSymbolRenderer.plotRect(in: size)
            let activeWirePaths = activePaths(in: rect)
            let suppliedPower = resolvedSuppliedPower()

            ZStack {
                Canvas { context, canvasSize in
                    _ = SchematicSymbolRenderer.drawSchematic(
                        in: &context,
                        size: canvasSize,
                        graph: graph,
                        solveResult: solveResult,
                        isStaticAnalysis: isStaticAnalysis,
                        lockedComponentIDs: lockedComponentIDs,
                        selectedSlotID: selectedSlotID
                    )
                }

                SignalFlowOverlayView(
                    activeWirePaths: activeWirePaths,
                    totalSuppliedPower: suppliedPower,
                    isEnabled: !isStaticAnalysis && !activeWirePaths.isEmpty,
                    reduceMotion: reduceMotion
                )

                // VoiceOver accessibility overlays and >= 44x44 tap targets for replaceable slots
                componentOverlayLayer(in: rect)
            }
            .frame(width: size.width, height: size.height)
        }
        .aspectRatio(1.42, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("challenge.schematicCanvas")
    }

    @ViewBuilder
    private func componentOverlayLayer(in plotRect: CGRect) -> some View {
        ForEach(graph.components) { component in
            if let layout = graph.presentation.componentLayouts[component.id],
               component.kind != .idealWire
                || layout.showUnknownBadge
                || layout.showCurrentArrow
                || layout.displayValueOverride != nil {
                let point = SchematicSymbolRenderer.project(layout.center, in: plotRect)
                let label = accessibilityDescription(for: component, layout: layout)

                if case .replaceableSlot = component.interactionRole,
                   let onSelectComponent {
                    Button {
                        onSelectComponent(component.id)
                    } label: {
                        Color.clear
                            .frame(
                                minWidth: ThemeTokens.minimumTouchTarget,
                                minHeight: ThemeTokens.minimumTouchTarget
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(point)
                    .accessibilityLabel(label)
                    .accessibilityValue(selectedSlotID == component.id ? "Selected" : "Tap to select slot")
                    .accessibilityAddTraits(selectedSlotID == component.id ? .isSelected : [])
                    .accessibilityIdentifier("schematic.slot.\(component.id.rawValue)")
                } else {
                    Color.clear
                        .frame(width: 44, height: 44)
                        .position(point)
                        .allowsHitTesting(false)
                        .accessibilityElement()
                        .accessibilityLabel(label)
                }
            }
        }
    }

    private func activePaths(in plotRect: CGRect) -> [Path] {
        guard !isStaticAnalysis else { return [] }
        return graph.presentation.wireSegments.compactMap { segment in
            guard segment.points.count >= 2 else { return nil }
            let state = SchematicSymbolRenderer.wireState(
                for: segment,
                graph: graph,
                solveResult: solveResult,
                isStaticAnalysis: isStaticAnalysis,
                lockedComponentIDs: lockedComponentIDs
            )
            guard state == .energized else { return nil }
            var path = Path()
            path.move(to: SchematicSymbolRenderer.project(segment.points[0], in: plotRect))
            for pt in segment.points.dropFirst() {
                path.addLine(to: SchematicSymbolRenderer.project(pt, in: plotRect))
            }
            return path
        }
    }

    private func resolvedSuppliedPower() -> Double {
        if case .solved(let solution) = solveResult {
            return solution.totalSuppliedPower
        }
        return 0
    }

    private func accessibilityDescription(
        for component: CircuitComponent,
        layout: ComponentLayout
    ) -> String {
        if let override = layout.displayValueOverride {
            return override
        }
        let name = component.label.isEmpty ? component.id.rawValue : component.label
        if layout.showUnknownBadge {
            return "\(name), unknown value"
        }
        if layout.hideNominalValue {
            return name
        }
        switch component.kind {
        case .resistor(let ohms):
            return "Resistor \(name), \(SchematicSymbolRenderer.formatScalar(ohms)) \(EngineeringUnit.ohm.accessibilityName)"
        case .dcVoltageSource(let volts):
            return "Direct current voltage source \(name), \(SchematicSymbolRenderer.formatScalar(volts)) \(EngineeringUnit.volt.accessibilityName)"
        case .dcCurrentSource(let amperes):
            return "Direct current source \(name), \(SchematicSymbolRenderer.formatScalar(amperes)) \(EngineeringUnit.ampere.accessibilityName)"
        case .idealSwitch(let isClosed):
            return "Switch \(name), \(isClosed ? "closed" : "open")"
        case .idealWire:
            return "Wire"
        }
    }
}
