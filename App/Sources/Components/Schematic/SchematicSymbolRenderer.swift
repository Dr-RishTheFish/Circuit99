import SwiftUI
import Circuit99Engine

/// Visual state of a wire segment or component symbol in the schematic canvas.
public enum SchematicElementState: Sendable {
    case energized
    case staticNominal
    case inactive
}

/// Pure non-isolated vector drawing primitives for IEEE circuit symbols, wires, junctions, and annotations.
public enum SchematicSymbolRenderer: Sendable {
    // MARK: - Coordinate Mapping

    /// Computes a centered, aspect-locked normalized drawing box with generous label margins.
    nonisolated public static func plotRect(in canvasSize: CGSize) -> CGRect {
        guard canvasSize.width > 20, canvasSize.height > 20 else {
            return CGRect(origin: .zero, size: canvasSize)
        }

        let horizontalMargin = max(24, canvasSize.width * 0.08)
        let verticalMargin = max(14, canvasSize.height * 0.085)
        let availableWidth = max(40, canvasSize.width - horizontalMargin * 2)
        let availableHeight = max(40, canvasSize.height - verticalMargin * 2)

        let minAspect: CGFloat = 1.42
        let maxAspect: CGFloat = 2.45
        let effectiveAspect = min(maxAspect, max(minAspect, availableWidth / availableHeight))
        let width: CGFloat
        let height: CGFloat

        if availableWidth / availableHeight > effectiveAspect {
            height = availableHeight
            width = height * effectiveAspect
        } else {
            width = availableWidth
            height = width / effectiveAspect
        }

        let originX = (canvasSize.width - width) / 2
        let originY = (canvasSize.height - height) / 2
        return CGRect(x: originX, y: originY, width: width, height: height)
    }

    nonisolated public static func project(_ point: SchematicPoint, in plotRect: CGRect) -> CGPoint {
        CGPoint(
            x: plotRect.minX + CGFloat(point.x) * plotRect.width,
            y: plotRect.minY + CGFloat(point.y) * plotRect.height
        )
    }

    // MARK: - State Resolution

    nonisolated public static func componentState(
        for component: CircuitComponent,
        solveResult: CircuitSolveResult?,
        isStaticAnalysis: Bool,
        lockedComponentIDs: Set<ComponentID>
    ) -> SchematicElementState {
        _ = lockedComponentIDs
        if isStaticAnalysis {
            return .staticNominal
        }

        switch solveResult {
        case .solved(let solution):
            if solution.energizedComponents.contains(component.id) {
                return .energized
            }
            return .inactive
        case .openCircuit(let diagnostics):
            if diagnostics.energizedComponents.contains(component.id) {
                return .energized
            }
            return .inactive
        case .invalid, .none:
            return .staticNominal
        }
    }

    nonisolated public static func wireState(
        for segment: WireSegment,
        graph: CircuitGraph,
        solveResult: CircuitSolveResult?,
        isStaticAnalysis: Bool,
        lockedComponentIDs: Set<ComponentID>
    ) -> SchematicElementState {
        if let associatedID = segment.associatedComponentID,
           let component = graph.component(id: associatedID) {
            return componentState(
                for: component,
                solveResult: solveResult,
                isStaticAnalysis: isStaticAnalysis,
                lockedComponentIDs: lockedComponentIDs
            )
        }

        if let branchGroupID = segment.branchGroupID {
            let groupComponents = graph.components.filter { component in
                graph.presentation.componentLayouts[component.id]?.branchGroupID == branchGroupID
            }
            if !groupComponents.isEmpty {
                if isStaticAnalysis {
                    return .staticNominal
                }
                switch solveResult {
                case .solved(let solution):
                    let anyEnergized = groupComponents.contains { solution.energizedComponents.contains($0.id) }
                    return anyEnergized ? .energized : .inactive
                case .openCircuit(let diagnostics):
                    let anyEnergized = groupComponents.contains { diagnostics.energizedComponents.contains($0.id) }
                    return anyEnergized ? .energized : .inactive
                case .invalid, .none:
                    return .staticNominal
                }
            }
        }

        if isStaticAnalysis {
            return .staticNominal
        }

        switch solveResult {
        case .solved(let solution):
            return solution.conductingComponents.isEmpty && solution.energizedComponents.isEmpty
                ? .inactive
                : .energized
        case .openCircuit(let diagnostics):
            return diagnostics.energizedComponents.isEmpty ? .inactive : .energized
        case .invalid, .none:
            return .staticNominal
        }
    }

    nonisolated public static func strokeColor(for state: SchematicElementState) -> Color {
        switch state {
        case .energized: ThemeTokens.signal
        case .staticNominal: ThemeTokens.cream.opacity(0.86)
        case .inactive: ThemeTokens.inactiveComponent
        }
    }

    /// Subtle engineering blueprint grid behind the schematic canvas (`#7CE0BA` at `~0.035` opacity).
    nonisolated public static func drawBlueprintGrid(
        in context: inout GraphicsContext,
        size: CGSize,
        spacing: CGFloat = 20
    ) {
        guard size.width > spacing, size.height > spacing, spacing > 0 else { return }
        var grid = Path()

        var x = spacing
        while x < size.width {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
            x += spacing
        }

        var y = spacing
        while y < size.height {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
            y += spacing
        }

        context.stroke(
            grid,
            with: .color(ThemeTokens.signal.opacity(0.03)),
            style: StrokeStyle(lineWidth: 0.5)
        )
    }

    // MARK: - Full Schematic Drawing Pass

    nonisolated public static func drawSchematic(
        in context: inout GraphicsContext,
        size: CGSize,
        graph: CircuitGraph,
        solveResult: CircuitSolveResult?,
        isStaticAnalysis: Bool,
        lockedComponentIDs: Set<ComponentID>,
        selectedSlotID: ComponentID?
    ) -> (activeWirePaths: [Path], totalSuppliedPower: Double) {
        drawBlueprintGrid(in: &context, size: size)
        let rect = plotRect(in: size)
        let presentation = graph.presentation

        var activeWirePaths: [Path] = []

        // 1. Draw orthogonal wire segments
        for segment in presentation.wireSegments {
            guard segment.points.count >= 2 else { continue }
            var path = Path()
            path.move(to: project(segment.points[0], in: rect))
            for pt in segment.points.dropFirst() {
                path.addLine(to: project(pt, in: rect))
            }

            let state = wireState(
                for: segment,
                graph: graph,
                solveResult: solveResult,
                isStaticAnalysis: isStaticAnalysis,
                lockedComponentIDs: lockedComponentIDs
            )
            strokeWire(path: path, state: state, in: &context)
            if state == .energized {
                activeWirePaths.append(path)
            }
        }

        // 2. Draw solder junction dots
        let junctionState: SchematicElementState = {
            if isStaticAnalysis { return .staticNominal }
            switch solveResult {
            case .solved(let s):
                return s.energizedComponents.isEmpty ? .inactive : .energized
            case .openCircuit(let d):
                return d.energizedComponents.isEmpty ? .inactive : .energized
            case .invalid, .none:
                return .staticNominal
            }
        }()

        let junctionColor = strokeColor(for: junctionState)
        for junction in presentation.junctionPoints {
            let center = project(junction, in: rect)
            let dot = Path(ellipseIn: CGRect(x: center.x - 3.5, y: center.y - 3.5, width: 7, height: 7))
            context.fill(dot, with: .color(junctionColor))
        }

        // 3. Draw all component symbols, knockouts, slot frames, and current arrows
        for component in graph.components {
            guard let layout = presentation.componentLayouts[component.id] else { continue }
            let state = componentState(
                for: component,
                solveResult: solveResult,
                isStaticAnalysis: isStaticAnalysis,
                lockedComponentIDs: lockedComponentIDs
            )
            let isSelected = selectedSlotID == component.id
            drawComponentBody(
                component,
                layout: layout,
                nodePositions: presentation.nodePositions,
                in: rect,
                state: state,
                isSelected: isSelected,
                isReplaceableSlot: {
                    if case .replaceableSlot = component.interactionRole,
                       !lockedComponentIDs.contains(component.id) { return true }
                    return false
                }(),
                context: &context
            )
        }

        // 4. Draw all component labels in a separate pass above knockouts/symbols
        for component in graph.components {
            guard let layout = presentation.componentLayouts[component.id] else { continue }
            drawComponentLabel(
                component,
                layout: layout,
                in: rect,
                canvasSize: size,
                context: &context
            )
        }

        // 5. Draw presentation annotations (V_out, ?, +, -), keeping node labels clear of target badges below them
        let targetBadges = presentation.annotations.filter { $0.style == .targetBadge }
        for annotation in presentation.annotations {
            var overridePoint: CGPoint?
            if annotation.style == .nodeLabel,
               let pairedBadge = targetBadges.first(where: { badge in
                   abs(annotation.position.x - badge.position.x) <= 0.03
                       && (badge.position.y - annotation.position.y) > 0
                       && (badge.position.y - annotation.position.y) <= 0.20
               }) {
                let badgePt = project(pairedBadge.position, in: rect)
                overridePoint = CGPoint(x: badgePt.x, y: badgePt.y - 21)
            }
            drawAnnotation(annotation, at: overridePoint, in: rect, context: &context)
        }

        let suppliedPower: Double = {
            if case .solved(let solution) = solveResult {
                return solution.totalSuppliedPower
            }
            return 0
        }()

        return (activeWirePaths, suppliedPower)
    }

    // MARK: - Wire & Symbol Primitives

    nonisolated private static func strokeWire(
        path: Path,
        state: SchematicElementState,
        in context: inout GraphicsContext
    ) {
        let color = strokeColor(for: state)
        if state == .energized {
            context.stroke(
                path,
                with: .color(ThemeTokens.signal.opacity(0.22)),
                style: StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)
            )
        }
        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: 2.25, lineCap: .round, lineJoin: .round)
        )
    }

    nonisolated private static func drawComponentBody(
        _ component: CircuitComponent,
        layout: ComponentLayout,
        nodePositions: [NodeID: SchematicPoint],
        in plotRect: CGRect,
        state: SchematicElementState,
        isSelected: Bool,
        isReplaceableSlot: Bool,
        context: inout GraphicsContext
    ) {
        let center = project(layout.center, in: plotRect)
        let axisLength = CGFloat(layout.span) * (layout.orientation == .horizontal ? plotRect.width : plotRect.height)
        let clampedSpan = max(36, axisLength)
        let color = isSelected ? ThemeTokens.brass : strokeColor(for: state)

        // Knock out any underlying wire segment across the active symbol body
        let bodySpan = clampedSpan * 0.72
        let bodyThickness: CGFloat = 24
        let knockoutRect: CGRect = layout.orientation == .horizontal
            ? CGRect(x: center.x - bodySpan / 2, y: center.y - bodyThickness / 2, width: bodySpan, height: bodyThickness)
            : CGRect(x: center.x - bodyThickness / 2, y: center.y - bodySpan / 2, width: bodyThickness, height: bodySpan)

        if component.kind != .idealWire {
            context.fill(Path(knockoutRect), with: .color(ThemeTokens.gameplayBackground))
        }

        // Draw component symbol vector geometry
        switch component.kind {
        case .resistor:
            drawResistor(
                center: center,
                span: clampedSpan,
                orientation: layout.orientation,
                color: color,
                state: state,
                context: &context
            )

        case .dcVoltageSource:
            let posIsFirst = isPositiveFirstAlongAxis(
                component: component,
                orientation: layout.orientation,
                nodePositions: nodePositions
            )
            drawDCVoltageSource(
                center: center,
                span: clampedSpan,
                orientation: layout.orientation,
                positiveFirstAlongAxis: posIsFirst,
                showPolarityMarkers: layout.showPolarityMarkers,
                color: color,
                state: state,
                context: &context
            )

        case .dcCurrentSource(let amperes):
            let posIsFirst = isPositiveFirstAlongAxis(
                component: component,
                orientation: layout.orientation,
                nodePositions: nodePositions
            )
            let forwardPointsPositiveToNegative = amperes >= 0
            let arrowPointsForward = posIsFirst ? forwardPointsPositiveToNegative : !forwardPointsPositiveToNegative
            drawDCCurrentSource(
                center: center,
                span: clampedSpan,
                orientation: layout.orientation,
                arrowForwardAlongAxis: arrowPointsForward,
                color: color,
                state: state,
                context: &context
            )

        case .idealSwitch(let isClosed):
            drawIdealSwitch(
                center: center,
                span: clampedSpan,
                orientation: layout.orientation,
                isClosed: isClosed,
                color: color,
                state: state,
                context: &context
            )

        case .idealWire:
            var path = Path()
            if layout.orientation == .horizontal {
                path.move(to: CGPoint(x: center.x - clampedSpan / 2, y: center.y))
                path.addLine(to: CGPoint(x: center.x + clampedSpan / 2, y: center.y))
            } else {
                path.move(to: CGPoint(x: center.x, y: center.y - clampedSpan / 2))
                path.addLine(to: CGPoint(x: center.x, y: center.y + clampedSpan / 2))
            }
            strokeWire(path: path, state: state, in: &context)
        }

        // Subtle slot framing for tappable Floor 09/10 slots
        if isReplaceableSlot {
            let slotPadding: CGFloat = 6
            let slotBox = CGRect(
                x: knockoutRect.minX - slotPadding,
                y: knockoutRect.minY - slotPadding,
                width: knockoutRect.width + slotPadding * 2,
                height: knockoutRect.height + slotPadding * 2
            )
            let slotPath = Path(roundedRect: slotBox, cornerRadius: 8)
            context.stroke(
                slotPath,
                with: .color(isSelected ? ThemeTokens.brass : ThemeTokens.mutedBrass.opacity(0.42)),
                style: StrokeStyle(
                    lineWidth: isSelected ? 2.0 : 1.0,
                    dash: isSelected ? [] : [4, 4]
                )
            )
        }

        // Current flow arrow overlay alongside component when flagged
        if layout.showCurrentArrow {
            let posIsFirst = isPositiveFirstAlongAxis(
                component: component,
                orientation: layout.orientation,
                nodePositions: nodePositions
            )
            let reverseFlag = layout.currentArrowDirection == .reverse
            let arrowForward = reverseFlag ? !posIsFirst : posIsFirst
            drawCurrentArrowOverlay(
                center: center,
                span: clampedSpan,
                orientation: layout.orientation,
                labelAnchor: layout.labelAnchor,
                forwardAlongAxis: arrowForward,
                color: state == .energized ? ThemeTokens.signal : ThemeTokens.cream.opacity(0.9),
                context: &context
            )
        }
    }

    /// Draws component value / unknown label clamped safely inside canvas bounds after all symbol knockouts.
    nonisolated private static func drawComponentLabel(
        _ component: CircuitComponent,
        layout: ComponentLayout,
        in plotRect: CGRect,
        canvasSize: CGSize,
        context: inout GraphicsContext
    ) {
        guard let labelText = formattedLabel(for: component, layout: layout) else { return }

        let center = project(layout.center, in: plotRect)
        let textColor = layout.showUnknownBadge ? ThemeTokens.displayAmber : ThemeTokens.cream
        let fontSize: CGFloat = plotRect.width < 235 ? 11.0 : 12.5
        let text = Text(labelText)
            .font(.system(size: fontSize, weight: .medium, design: .default).monospacedDigit())
            .foregroundStyle(textColor)
        let resolvedText = context.resolve(text)
        let measuredSize = resolvedText.measure(in: CGSize(width: max(120, canvasSize.width), height: 48))

        let offsetDistance: CGFloat = {
            if case .dcVoltageSource = component.kind { return 22 }
            return 16
        }()

        var position: CGPoint
        let anchor: UnitPoint
        switch layout.labelAnchor {
        case .top:
            position = CGPoint(x: center.x, y: center.y - offsetDistance)
            anchor = .bottom
            position.x = min(max(position.x, measuredSize.width / 2 + 2), max(measuredSize.width / 2 + 2, canvasSize.width - measuredSize.width / 2 - 2))
            position.y = max(measuredSize.height + 2, position.y)
        case .bottom:
            position = CGPoint(x: center.x, y: center.y + offsetDistance)
            anchor = .top
            position.x = min(max(position.x, measuredSize.width / 2 + 2), max(measuredSize.width / 2 + 2, canvasSize.width - measuredSize.width / 2 - 2))
            position.y = min(max(2, canvasSize.height - measuredSize.height - 2), position.y)
        case .left:
            position = CGPoint(x: center.x - offsetDistance - 2, y: center.y)
            anchor = .trailing
            position.x = max(measuredSize.width + 2, position.x)
        case .right:
            position = CGPoint(x: center.x + offsetDistance + 2, y: center.y)
            anchor = .leading
            position.x = min(max(2, canvasSize.width - measuredSize.width - 2), position.x)
        }

        context.draw(resolvedText, at: position, anchor: anchor)
    }

    /// IEEE 6-peak zigzag resistor (`∧∨∧∨∧∨`) centered at `center` along `orientation`.
    nonisolated private static func drawResistor(
        center: CGPoint,
        span: CGFloat,
        orientation: ComponentOrientation,
        color: Color,
        state: SchematicElementState,
        context: inout GraphicsContext
    ) {
        let halfSpan = span / 2
        let zigzagHalfLength = min(span * 0.34, 34)
        let amplitude = min(span * 0.125, 8.5)
        let peakPositions: [CGFloat] = [1, 3, 5, 7, 9, 11]

        func point(along u: CGFloat, perp v: CGFloat) -> CGPoint {
            orientation == .horizontal
                ? CGPoint(x: center.x + u, y: center.y + v)
                : CGPoint(x: center.x + v, y: center.y + u)
        }

        var path = Path()
        path.move(to: point(along: -halfSpan, perp: 0))
        path.addLine(to: point(along: -zigzagHalfLength, perp: 0))

        for (index, stepNumerator) in peakPositions.enumerated() {
            let fraction = stepNumerator / 12.0
            let u = -zigzagHalfLength + fraction * (zigzagHalfLength * 2)
            let sign: CGFloat = index.isMultiple(of: 2) ? -1 : 1
            path.addLine(to: point(along: u, perp: sign * amplitude))
        }

        path.addLine(to: point(along: zigzagHalfLength, perp: 0))
        path.addLine(to: point(along: halfSpan, perp: 0))

        strokeSymbolPath(path, color: color, state: state, lineWidth: 2.25, context: &context)
    }

    /// DC voltage source: long `+` plate toward `positiveTerminal` and shorter, thicker `-` plate toward `negativeTerminal`.
    nonisolated private static func drawDCVoltageSource(
        center: CGPoint,
        span: CGFloat,
        orientation: ComponentOrientation,
        positiveFirstAlongAxis: Bool,
        showPolarityMarkers: Bool,
        color: Color,
        state: SchematicElementState,
        context: inout GraphicsContext
    ) {
        let halfSpan = span / 2
        let plateHalfGap: CGFloat = 4.0
        let posU: CGFloat = positiveFirstAlongAxis ? -plateHalfGap : plateHalfGap
        let negU: CGFloat = -posU
        let longPlateHalfWidth: CGFloat = 15.0
        let shortPlateHalfWidth: CGFloat = 8.0

        func point(along u: CGFloat, perp v: CGFloat) -> CGPoint {
            orientation == .horizontal
                ? CGPoint(x: center.x + u, y: center.y + v)
                : CGPoint(x: center.x + v, y: center.y + u)
        }

        // Lead wires connecting outer span to each plate
        var leads = Path()
        let firstPlateU = min(posU, negU)
        let secondPlateU = max(posU, negU)
        leads.move(to: point(along: -halfSpan, perp: 0))
        leads.addLine(to: point(along: firstPlateU, perp: 0))
        leads.move(to: point(along: secondPlateU, perp: 0))
        leads.addLine(to: point(along: halfSpan, perp: 0))
        strokeSymbolPath(leads, color: color, state: state, lineWidth: 2.25, context: &context)

        // Long positive plate
        var longPlate = Path()
        longPlate.move(to: point(along: posU, perp: -longPlateHalfWidth))
        longPlate.addLine(to: point(along: posU, perp: longPlateHalfWidth))
        strokeSymbolPath(longPlate, color: color, state: state, lineWidth: 2.25, context: &context)

        // Short thicker negative plate
        var shortPlate = Path()
        shortPlate.move(to: point(along: negU, perp: -shortPlateHalfWidth))
        shortPlate.addLine(to: point(along: negU, perp: shortPlateHalfWidth))
        strokeSymbolPath(shortPlate, color: color, state: state, lineWidth: 3.25, context: &context)

        if showPolarityMarkers {
            let plusPos = point(along: posU + (positiveFirstAlongAxis ? -11 : 11), perp: 13)
            let minusPos = point(along: negU + (positiveFirstAlongAxis ? 11 : -11), perp: 13)
            context.draw(
                Text("+").font(.system(size: 12, weight: .semibold)).foregroundStyle(ThemeTokens.cream),
                at: plusPos,
                anchor: .center
            )
            context.draw(
                Text("−").font(.system(size: 12, weight: .semibold)).foregroundStyle(ThemeTokens.cream),
                at: minusPos,
                anchor: .center
            )
        }
    }

    /// DC current source: circle with directional arrow inside.
    nonisolated private static func drawDCCurrentSource(
        center: CGPoint,
        span: CGFloat,
        orientation: ComponentOrientation,
        arrowForwardAlongAxis: Bool,
        color: Color,
        state: SchematicElementState,
        context: inout GraphicsContext
    ) {
        let halfSpan = span / 2
        let radius: CGFloat = min(15.0, span * 0.25)

        func point(along u: CGFloat, perp v: CGFloat) -> CGPoint {
            orientation == .horizontal
                ? CGPoint(x: center.x + u, y: center.y + v)
                : CGPoint(x: center.x + v, y: center.y + u)
        }

        var leads = Path()
        leads.move(to: point(along: -halfSpan, perp: 0))
        leads.addLine(to: point(along: -radius, perp: 0))
        leads.move(to: point(along: radius, perp: 0))
        leads.addLine(to: point(along: halfSpan, perp: 0))
        strokeSymbolPath(leads, color: color, state: state, lineWidth: 2.25, context: &context)

        let circle = Path(
            ellipseIn: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
        )
        strokeSymbolPath(circle, color: color, state: state, lineWidth: 2.25, context: &context)

        let dir: CGFloat = arrowForwardAlongAxis ? 1 : -1
        let arrowTip = point(along: dir * (radius * 0.56), perp: 0)
        let arrowTail = point(along: -dir * (radius * 0.56), perp: 0)
        let wingBack = dir * (radius * 0.14)
        let wingSpread: CGFloat = 4.5

        var arrow = Path()
        arrow.move(to: arrowTail)
        arrow.addLine(to: arrowTip)
        arrow.move(to: point(along: wingBack, perp: -wingSpread))
        arrow.addLine(to: arrowTip)
        arrow.addLine(to: point(along: wingBack, perp: wingSpread))
        strokeSymbolPath(arrow, color: color, state: state, lineWidth: 2.0, context: &context)
    }

    /// Ideal SPST switch with terminal contact dots and angled blade when open.
    nonisolated private static func drawIdealSwitch(
        center: CGPoint,
        span: CGFloat,
        orientation: ComponentOrientation,
        isClosed: Bool,
        color: Color,
        state: SchematicElementState,
        context: inout GraphicsContext
    ) {
        let halfSpan = span / 2
        let contactOffset = min(15.0, span * 0.25)
        let contactRadius: CGFloat = 3.0

        func point(along u: CGFloat, perp v: CGFloat) -> CGPoint {
            orientation == .horizontal
                ? CGPoint(x: center.x + u, y: center.y + v)
                : CGPoint(x: center.x + v, y: center.y + u)
        }

        var leads = Path()
        leads.move(to: point(along: -halfSpan, perp: 0))
        leads.addLine(to: point(along: -contactOffset, perp: 0))
        leads.move(to: point(along: contactOffset, perp: 0))
        leads.addLine(to: point(along: halfSpan, perp: 0))
        strokeSymbolPath(leads, color: color, state: state, lineWidth: 2.25, context: &context)

        let firstContact = point(along: -contactOffset, perp: 0)
        let secondContact = point(along: contactOffset, perp: 0)
        for contact in [firstContact, secondContact] {
            let dot = Path(
                ellipseIn: CGRect(
                    x: contact.x - contactRadius,
                    y: contact.y - contactRadius,
                    width: contactRadius * 2,
                    height: contactRadius * 2
                )
            )
            context.fill(dot, with: .color(color))
        }

        var blade = Path()
        blade.move(to: firstContact)
        if isClosed {
            blade.addLine(to: secondContact)
        } else {
            let bladeLength = contactOffset * 2
            let angle = -32.0 * .pi / 180.0
            blade.addLine(
                to: point(
                    along: -contactOffset + bladeLength * CGFloat(cos(angle)),
                    perp: bladeLength * CGFloat(sin(angle))
                )
            )
        }
        strokeSymbolPath(blade, color: color, state: state, lineWidth: 2.25, context: &context)
    }

    nonisolated private static func drawCurrentArrowOverlay(
        center: CGPoint,
        span: CGFloat,
        orientation: ComponentOrientation,
        labelAnchor: LabelAnchor,
        forwardAlongAxis: Bool,
        color: Color,
        context: inout GraphicsContext
    ) {
        let dir: CGFloat = forwardAlongAxis ? 1 : -1
        let perpSign: CGFloat = (labelAnchor == .top || labelAnchor == .left) ? 1 : -1
        let offsetPerp: CGFloat = perpSign * 14
        let arrowCenter = orientation == .horizontal
            ? CGPoint(x: center.x, y: center.y + offsetPerp)
            : CGPoint(x: center.x + offsetPerp, y: center.y)

        func pt(along u: CGFloat, perp v: CGFloat) -> CGPoint {
            orientation == .horizontal
                ? CGPoint(x: arrowCenter.x + u, y: arrowCenter.y + v)
                : CGPoint(x: arrowCenter.x + v, y: arrowCenter.y + u)
        }

        let halfLen = min(14.0, span * 0.2)
        var path = Path()
        path.move(to: pt(along: -dir * halfLen, perp: 0))
        path.addLine(to: pt(along: dir * halfLen, perp: 0))
        path.move(to: pt(along: dir * (halfLen - 5), perp: -4))
        path.addLine(to: pt(along: dir * halfLen, perp: 0))
        path.addLine(to: pt(along: dir * (halfLen - 5), perp: 4))

        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
        )
    }

    nonisolated private static func drawAnnotation(
        _ annotation: SchematicAnnotation,
        at overridePoint: CGPoint? = nil,
        in plotRect: CGRect,
        context: inout GraphicsContext
    ) {
        let point = overridePoint ?? project(annotation.position, in: plotRect)
        switch annotation.style {
        case .nodeLabel:
            let text = Text(annotation.text)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(ThemeTokens.secondaryText)
            context.draw(text, at: point, anchor: .center)

        case .targetBadge:
            let badgeRect = CGRect(x: point.x - 16, y: point.y - 11, width: 32, height: 22)
            let pill = Path(roundedRect: badgeRect, cornerRadius: 6)
            context.fill(pill, with: .color(ThemeTokens.diagnosticCardSurface))
            context.stroke(pill, with: .color(ThemeTokens.displayAmber), lineWidth: 1.25)
            let text = Text(annotation.text)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(ThemeTokens.displayAmber)
            context.draw(text, at: point, anchor: .center)

        case .polarityPlus, .polarityMinus:
            let text = Text(annotation.text)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(ThemeTokens.cream)
            context.draw(text, at: point, anchor: .center)
        }
    }

    nonisolated private static func strokeSymbolPath(
        _ path: Path,
        color: Color,
        state: SchematicElementState,
        lineWidth: CGFloat,
        context: inout GraphicsContext
    ) {
        if state == .energized {
            context.stroke(
                path,
                with: .color(ThemeTokens.signal.opacity(0.24)),
                style: StrokeStyle(lineWidth: lineWidth + 3.5, lineCap: .round, lineJoin: .round)
            )
        }
        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        )
    }

    nonisolated private static func isPositiveFirstAlongAxis(
        component: CircuitComponent,
        orientation: ComponentOrientation,
        nodePositions: [NodeID: SchematicPoint]
    ) -> Bool {
        guard let posPt = nodePositions[component.positiveTerminal],
              let negPt = nodePositions[component.negativeTerminal] else {
            return true
        }
        switch orientation {
        case .horizontal:
            return posPt.x <= negPt.x
        case .vertical:
            return posPt.y <= negPt.y
        }
    }

    nonisolated private static func formattedLabel(
        for component: CircuitComponent,
        layout: ComponentLayout
    ) -> String? {
        if let override = layout.displayValueOverride {
            return override
        }
        if layout.showUnknownBadge {
            return component.label.isEmpty ? "?" : "\(component.label) = ?"
        }
        if layout.hideNominalValue {
            return component.label.isEmpty ? nil : component.label
        }

        switch component.kind {
        case .resistor(let ohms):
            let formatted = formatScalar(ohms)
            return component.label.isEmpty ? "\(formatted) Ω" : "\(component.label) = \(formatted) Ω"

        case .dcVoltageSource(let volts):
            let formatted = formatScalar(volts)
            let lowered = component.label.lowercased()
            if component.label.isEmpty || lowered == "vs" || lowered == "v_s" {
                return "\(formatted) V"
            }
            return "\(component.label) = \(formatted) V"

        case .dcCurrentSource(let amperes):
            let formatted = formatScalar(amperes)
            return component.label.isEmpty ? "\(formatted) A" : "\(component.label) = \(formatted) A"

        case .idealSwitch(let isClosed):
            let stateText = isClosed ? "CLOSED" : "OPEN"
            return component.label.isEmpty ? stateText : "\(component.label) · \(stateText)"

        case .idealWire:
            return component.label.isEmpty ? nil : component.label
        }
    }

    nonisolated public static func formatScalar(_ value: Double) -> String {
        if abs(value - value.rounded()) < 1e-6 {
            return String(Int(value.rounded()))
        }
        var formatted = String(format: "%.2f", value)
        while formatted.contains(".") && formatted.hasSuffix("0") {
            formatted.removeLast()
        }
        if formatted.hasSuffix(".") {
            formatted.removeLast()
        }
        return formatted
    }
}
