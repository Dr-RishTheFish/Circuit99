import SwiftUI
import Circuit99Engine

/// Primary interactive engineering challenge screen supporting tuning, analysis, repair, and multi-stage modes.
public struct ChallengeView: View {
    private let session: ChallengeSessionState
    private let preview: ChallengePreview
    private let showTimer: Bool
    private let reduceMotion: Bool
    private let onSliderChange: @MainActor (ComponentID, Double) -> Void
    private let onSubmit: @MainActor () -> Void
    private let onToggleHintDrawer: @MainActor () -> Void
    private let onRevealNextHint: @MainActor () -> Void
    private let onApplyAssistedSolution: @MainActor () -> Void
    private let onRestart: @MainActor () -> Void
    private let onReturnToElevator: @MainActor () -> Void
    private let onSelectSlot: @MainActor (ComponentID?) -> Void
    private let onAssignSlotOption: @MainActor (ComponentID, SlotPartOption) -> Void
    private let onNumericalInputChange: @MainActor (String) -> Void
    private let onKeyTapFeedback: (@MainActor () -> Void)?

    public init(
        session: ChallengeSessionState,
        preview: ChallengePreview,
        showTimer: Bool,
        reduceMotion: Bool,
        onSliderChange: @escaping @MainActor (ComponentID, Double) -> Void,
        onSubmit: @escaping @MainActor () -> Void,
        onToggleHintDrawer: @escaping @MainActor () -> Void,
        onRevealNextHint: @escaping @MainActor () -> Void,
        onApplyAssistedSolution: @escaping @MainActor () -> Void,
        onRestart: @escaping @MainActor () -> Void,
        onReturnToElevator: @escaping @MainActor () -> Void,
        onSelectSlot: @escaping @MainActor (ComponentID?) -> Void = { _ in },
        onAssignSlotOption: @escaping @MainActor (ComponentID, SlotPartOption) -> Void = { _, _ in },
        onNumericalInputChange: @escaping @MainActor (String) -> Void = { _ in },
        onKeyTapFeedback: (@MainActor () -> Void)? = nil
    ) {
        self.session = session
        self.preview = preview
        self.showTimer = showTimer
        self.reduceMotion = reduceMotion
        self.onSliderChange = onSliderChange
        self.onSubmit = onSubmit
        self.onToggleHintDrawer = onToggleHintDrawer
        self.onRevealNextHint = onRevealNextHint
        self.onApplyAssistedSolution = onApplyAssistedSolution
        self.onRestart = onRestart
        self.onReturnToElevator = onReturnToElevator
        self.onSelectSlot = onSelectSlot
        self.onAssignSlotOption = onAssignSlotOption
        self.onNumericalInputChange = onNumericalInputChange
        self.onKeyTapFeedback = onKeyTapFeedback
    }

    private var paddedFloorLabel: String {
        String(format: "FLOOR %02d", max(1, session.instance.floorID))
    }

    private var adjustableSliders: [(index: Int, component: CircuitComponent, spec: SliderParameterSpec)] {
        var result: [(index: Int, component: CircuitComponent, spec: SliderParameterSpec)] = []
        for component in preview.effectiveGraph.components {
            guard session.currentStage.editableComponentIDs.contains(component.id),
                  case .slider(let spec) = component.interactionRole
            else {
                continue
            }
            result.append((result.count, component, spec))
        }
        return result
    }

    private var editableSlots: [(component: CircuitComponent, spec: SlotSpec)] {
        var result: [(component: CircuitComponent, spec: SlotSpec)] = []
        for component in preview.effectiveGraph.components {
            guard session.currentStage.editableComponentIDs.contains(component.id),
                  case .replaceableSlot(let spec) = component.interactionRole
            else {
                continue
            }
            result.append((component, spec))
        }
        return result
    }

    private var activeSlot: (component: CircuitComponent, spec: SlotSpec)? {
        if let selectedID = session.workingState.selectedSlotID,
           let matched = editableSlots.first(where: { $0.component.id == selectedID }) {
            return matched
        }
        if editableSlots.count == 1 {
            return editableSlots[0]
        }
        return nil
    }

    private var resolvedKeypadUnit: EngineeringUnit {
        if let unit = session.currentStage.keypadUnit {
            return unit
        }
        if case .numericalAnswer(let spec) = session.currentStage.validationPolicy {
            return spec.unit
        }
        return .ohm
    }

    private var roundingInstruction: String? {
        if case .numericalAnswer(let spec) = session.currentStage.validationPolicy {
            return spec.roundingInstruction
        }
        return nil
    }

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .gameplay)

            VStack(spacing: 0) {
                topUtilityRow
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.top, ThemeTokens.spacingXS)

                GeometryReader { geometry in
                    let isCompactHeight = geometry.size.height < 580
                    let schematicCap = resolvedSchematicMaxHeight(
                        for: geometry.size.height,
                        isCompactHeight: isCompactHeight
                    )

                    ViewThatFits(in: .vertical) {
                        challengeBodyContent(
                            schematicMaxHeight: schematicCap,
                            isScrollable: false,
                            isCompactHeight: isCompactHeight
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                        ScrollView(showsIndicators: false) {
                            challengeBodyContent(
                                schematicMaxHeight: schematicCap,
                                isScrollable: true,
                                isCompactHeight: isCompactHeight
                            )
                            .padding(.bottom, ThemeTokens.spacingSM)
                        }
                    }
                    .padding(.horizontal, ThemeTokens.outerPadding)
                }

                bottomActionDock
            }
        }
    }

    private func resolvedSchematicMaxHeight(
        for workspaceHeight: CGFloat,
        isCompactHeight: Bool
    ) -> CGFloat {
        if isCompactHeight {
            if session.instance.stages.count > 1 && session.currentStage.usesNumericKeypad {
                return min(110, max(100, workspaceHeight * 0.20))
            }
            if session.currentStage.usesNumericKeypad {
                return min(126, max(104, workspaceHeight * 0.24))
            }
            if !editableSlots.isEmpty || adjustableSliders.count > 1 {
                return min(152, max(118, workspaceHeight * 0.29))
            }
            return min(215, max(145, workspaceHeight * 0.40))
        }

        if session.instance.stages.count > 1 && session.currentStage.usesNumericKeypad {
            return min(168, max(135, workspaceHeight * 0.25))
        }
        if session.currentStage.usesNumericKeypad {
            return min(215, max(140, workspaceHeight * 0.33))
        }
        if !editableSlots.isEmpty || adjustableSliders.count > 1 {
            return min(235, max(145, workspaceHeight * 0.35))
        }
        return min(265, max(165, workspaceHeight * 0.44))
    }

    private var topUtilityRow: some View {
        HStack(spacing: ThemeTokens.spacingXS) {
            Button(action: onReturnToElevator) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                    Text("ELEVATOR")
                        .circuitTypography(.trackedCaption, weight: .medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .foregroundStyle(ThemeTokens.mutedBrass)
                .frame(minWidth: ThemeTokens.minimumTouchTarget, minHeight: ThemeTokens.minimumTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("challenge.elevatorButton")
            .accessibilityLabel("Return to Elevator")

            Spacer(minLength: 4)

            Text(paddedFloorLabel)
                .circuitTypography(.trackedCaption, weight: .medium)
                .foregroundStyle(ThemeTokens.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityIdentifier("challenge.floorLabel")

            Spacer(minLength: 4)

            HStack(spacing: ThemeTokens.spacingXS) {
                if showTimer {
                    let timerText = EngineeringFormatter.elapsedTimer(session.activeElapsedSeconds)
                    Text(timerText)
                        .circuitTypography(.monospacedTimer)
                        .foregroundStyle(ThemeTokens.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .accessibilityIdentifier("challenge.timerLabel")
                        .accessibilityHint("Elapsed floor timer")
                }

                Button(action: onRestart) {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(MutedHeaderIconButtonStyle(tintColor: ThemeTokens.mutedBrass))
                .accessibilityIdentifier("challenge.restartButton")
                .accessibilityLabel("Restart Challenge")
            }
        }
    }

    private var bottomActionDock: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(ThemeTokens.mutedBrass.opacity(0.14))
                .frame(height: 1)

            Button(action: onSubmit) {
                Text(session.currentStage.primaryButtonTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .padding(.horizontal, ThemeTokens.outerPadding)
            .padding(.top, 6)
            .padding(.bottom, 8)
            .accessibilityIdentifier("challenge.primaryActionButton")
        }
        .background(ThemeTokens.gameplayBackground.opacity(0.96))
    }

    private var slotTapHandler: (@MainActor (ComponentID) -> Void)? {
        guard !editableSlots.isEmpty else { return nil }
        let selectAction = onSelectSlot
        return { componentID in
            selectAction(componentID)
        }
    }

    @ViewBuilder
    private func challengeBodyContent(
        schematicMaxHeight: CGFloat,
        isScrollable: Bool,
        isCompactHeight: Bool
    ) -> some View {
        VStack(spacing: isCompactHeight ? 4 : ThemeTokens.spacingXS) {
            if session.instance.stages.count > 1 {
                StageProgressHeaderView(
                    currentStageIndex: session.currentStageIndex,
                    totalStages: session.instance.stages.count,
                    stageTitle: session.currentStage.title,
                    completedStageIndices: session.completedStageIndices
                )
                .padding(.top, isCompactHeight ? 0 : 2)
            }

            heroHeader(isCompactHeight: isCompactHeight)
                .padding(.top, isCompactHeight ? 0 : (session.instance.stages.count > 1 ? 2 : ThemeTokens.spacingXS))

            SchematicCanvasView(
                graph: preview.effectiveGraph,
                solveResult: preview.solveResult,
                isStaticAnalysis: session.instance.mode == .analysis,
                selectedSlotID: activeSlot?.component.id ?? session.workingState.selectedSlotID,
                lockedComponentIDs: session.workingState.lockedComponentIDs,
                reduceMotion: reduceMotion,
                onSelectComponent: slotTapHandler
            )
            .frame(maxHeight: schematicMaxHeight)
            .frame(minHeight: isCompactHeight ? 100 : 135)

            if !preview.liveMeasurements.isEmpty {
                liveMeasurementsRow(isCompactHeight: isCompactHeight)
            }

            if let feedback = session.lastFeedback {
                DiagnosticBannerView(feedback: feedback)
                    .transition(.opacity)
            }

            EngineersNotesDrawer(
                hints: session.currentStage.hints,
                highestTierRevealed: session.highestHintTierRevealed,
                isOpen: session.isHintDrawerOpen,
                shouldOfferAssistedSolution: session.shouldOfferAssistedSolution,
                isAssisted: session.isAssisted,
                reduceMotion: reduceMotion,
                onToggle: onToggleHintDrawer,
                onRevealNextHint: onRevealNextHint,
                onApplyAssistedSolution: onApplyAssistedSolution
            )

            if !isScrollable {
                Spacer(minLength: isCompactHeight ? 0 : 2)
            }

            stageInputControls(isCompactHeight: isCompactHeight)
                .padding(.bottom, isScrollable ? 0 : (isCompactHeight ? 2 : ThemeTokens.spacingXS))
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: session.lastFeedback)
    }

    @ViewBuilder
    private func stageInputControls(isCompactHeight: Bool) -> some View {
        if session.currentStage.usesNumericKeypad {
            InstrumentKeypadView(
                input: session.workingState.numericalInput,
                unit: resolvedKeypadUnit,
                allowsSign: session.currentStage.keypadAllowsSign,
                isEnabled: !session.isCompleted,
                compactLayout: isCompactHeight,
                roundingHint: roundingInstruction,
                onInputChange: onNumericalInputChange,
                onKeyTapFeedback: onKeyTapFeedback
            )
        }

        if !adjustableSliders.isEmpty {
            VStack(spacing: adjustableSliders.count > 1 ? ThemeTokens.spacingXS : ThemeTokens.spacingSM) {
                ForEach(adjustableSliders, id: \.component.id) { item in
                    PrecisionSliderView(
                        spec: item.spec,
                        value: sliderCurrentValue(for: item.component, spec: item.spec),
                        isEnabled: !session.isCompleted,
                        compactSpacing: adjustableSliders.count > 1 || (isCompactHeight && session.instance.stages.count > 1),
                        onChange: { newValue in
                            onSliderChange(item.component.id, newValue)
                        }
                    )
                    .accessibilityIdentifier(
                        item.index == 0
                            ? "challenge.resistanceSlider"
                            : "challenge.slider.\(item.component.id.rawValue)"
                    )
                }
            }
        }

        if let slot = activeSlot {
            let selectedOptionID = slot.spec.availableOptions.first { option in
                option.kind == slot.component.kind && option.faultState == slot.component.faultState
            }?.id

            ComponentTrayView(
                slotLabel: slot.spec.slotLabel,
                options: slot.spec.availableOptions,
                selectedOptionID: selectedOptionID,
                isEnabled: !session.isCompleted,
                compactLayout: isCompactHeight,
                onSelectOption: { option in
                    onAssignSlotOption(slot.component.id, option)
                }
            )
        } else if editableSlots.count > 1 {
            Text("Tap a schematic slot above to inspect and replace a part.")
                .circuitTypography(.subheadline)
                .foregroundStyle(ThemeTokens.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, ThemeTokens.spacingMD)
                .padding(.vertical, isCompactHeight ? 8 : ThemeTokens.spacingSM)
                .brassCardSurface(
                    fillColor: ThemeTokens.gameplayCardSurface,
                    borderColor: ThemeTokens.mutedBrass.opacity(0.35)
                )
                .accessibilityIdentifier("challenge.slotSelectionPrompt")
        }
    }

    private func heroHeader(isCompactHeight: Bool) -> some View {
        VStack(spacing: isCompactHeight ? 2 : 4) {
            Text(session.instance.topicTitle.uppercased())
                .circuitTypography(.screenTitle)
                .foregroundStyle(ThemeTokens.cream)
                .multilineTextAlignment(.center)
                .lineLimit(isCompactHeight ? 2 : nil)
                .minimumScaleFactor(isCompactHeight ? 0.78 : 1.0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("challenge.topicTitle")

            Text(session.currentStage.objectiveText)
                .circuitTypography(.body)
                .foregroundStyle(ThemeTokens.cream.opacity(0.84))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(isCompactHeight ? 0.88 : 1.0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("challenge.instructionText")
        }
        .frame(maxWidth: .infinity)
    }

    private func liveMeasurementsRow(isCompactHeight: Bool) -> some View {
        let count = preview.liveMeasurements.count
        let isSingle = count == 1
        return Group {
            if isSingle {
                measurementPillsHStack(
                    measurements: preview.liveMeasurements,
                    isSingle: true,
                    isCompactHeight: isCompactHeight
                )
            } else if count == 3 {
                ViewThatFits(in: .horizontal) {
                    measurementPillsHStack(
                        measurements: preview.liveMeasurements,
                        isSingle: false,
                        isCompactHeight: isCompactHeight
                    )

                    VStack(spacing: isCompactHeight ? 4 : 6) {
                        measurementPillsHStack(
                            measurements: Array(preview.liveMeasurements.prefix(2)),
                            isSingle: false,
                            isCompactHeight: isCompactHeight
                        )
                        measurementPill(
                            for: preview.liveMeasurements[2],
                            isSingle: false,
                            isCompactHeight: isCompactHeight
                        )
                    }

                    VStack(spacing: 6) {
                        ForEach(preview.liveMeasurements) { measurement in
                            measurementPill(
                                for: measurement,
                                isSingle: false,
                                isCompactHeight: isCompactHeight
                            )
                        }
                    }
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    measurementPillsHStack(
                        measurements: preview.liveMeasurements,
                        isSingle: false,
                        isCompactHeight: isCompactHeight
                    )
                    VStack(spacing: 6) {
                        ForEach(preview.liveMeasurements) { measurement in
                            measurementPill(
                                for: measurement,
                                isSingle: false,
                                isCompactHeight: isCompactHeight
                            )
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func measurementPillsHStack(
        measurements: [LiveMeasurement],
        isSingle: Bool,
        isCompactHeight: Bool
    ) -> some View {
        HStack(spacing: isSingle ? ThemeTokens.spacingSM : 6) {
            ForEach(measurements) { measurement in
                measurementPill(
                    for: measurement,
                    isSingle: isSingle,
                    isCompactHeight: isCompactHeight
                )
            }
        }
    }

    private func measurementPill(
        for measurement: LiveMeasurement,
        isSingle: Bool,
        isCompactHeight: Bool
    ) -> some View {
        let valueWithUnit = measurement.formattedValue.hasSuffix(measurement.unit.rawValue)
            ? measurement.formattedValue
            : "\(measurement.formattedValue) \(measurement.unit.rawValue)"

        return Text("\(measurement.label) = \(valueWithUnit)")
            .circuitTypography(isSingle ? .monospacedReadout : .monospacedValue)
            .foregroundStyle(ThemeTokens.signal)
            .lineLimit(1)
            .minimumScaleFactor(isSingle ? 0.8 : 0.72)
            .padding(.horizontal, isSingle ? 22 : (isCompactHeight ? 8 : 10))
            .padding(.vertical, isSingle ? 9 : (isCompactHeight ? 4 : 7))
            .background(
                RoundedRectangle(cornerRadius: isSingle ? 14 : 10, style: .continuous)
                    .fill(ThemeTokens.gameplayBackground.opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: isSingle ? 14 : 10, style: .continuous)
                    .strokeBorder(ThemeTokens.signal.opacity(0.88), lineWidth: isSingle ? 1.5 : 1.2)
            )
            .shadow(color: ThemeTokens.signal.opacity(0.18), radius: isSingle ? 8 : 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(measurement.label) = \(valueWithUnit)")
            .accessibilityValue("\(measurement.formattedValue) \(measurement.unit.accessibilityName)")
            .accessibilityIdentifier(
                isSingle
                    ? "challenge.liveReadoutPill"
                    : "challenge.liveReadoutPill.\(measurement.id)"
            )
    }

    private func sliderCurrentValue(
        for component: CircuitComponent,
        spec: SliderParameterSpec
    ) -> Double {
        if case .resistor(let ohms) = component.kind {
            return ohms
        }
        return spec.initialValue
    }
}
