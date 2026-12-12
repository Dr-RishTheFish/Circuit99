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

                SchematicAccessibilityOverlay(
                    graph: graph,
                    plotRect: rect,
                    solveResult: solveResult,
                    isStaticAnalysis: isStaticAnalysis,
                    selectedSlotID: selectedSlotID,
                    lockedComponentIDs: lockedComponentIDs,
                    onSelectSlot: onSelectComponent
                )
            }
            .frame(width: size.width, height: size.height)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("challenge.schematicCanvas")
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
}
