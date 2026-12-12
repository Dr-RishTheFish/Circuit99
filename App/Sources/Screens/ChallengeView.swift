import SwiftUI
import Circuit99Engine

/// Primary interactive engineering challenge screen matching `03-ohms-law.png` with adaptive SE/AX layout.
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
        onReturnToElevator: @escaping @MainActor () -> Void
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

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .gameplay)

            VStack(spacing: 0) {
                topUtilityRow
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.top, ThemeTokens.spacingXS)

                GeometryReader { geometry in
                    let schematicCap = min(245, max(165, geometry.size.height * 0.36))

                    ViewThatFits(in: .vertical) {
                        challengeBodyContent(schematicMaxHeight: schematicCap, isScrollable: false)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                        ScrollView(showsIndicators: false) {
                            challengeBodyContent(schematicMaxHeight: schematicCap, isScrollable: true)
                                .padding(.bottom, ThemeTokens.spacingLG)
                        }
                    }
                    .padding(.horizontal, ThemeTokens.outerPadding)
                }
            }
        }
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

    @ViewBuilder
    private func challengeBodyContent(schematicMaxHeight: CGFloat, isScrollable: Bool) -> some View {
        VStack(spacing: ThemeTokens.spacingSM) {
            heroHeader
                .padding(.top, ThemeTokens.spacingXS)

            if !isScrollable {
                Spacer(minLength: 4)
            }

            SchematicCanvasView(
                graph: preview.effectiveGraph,
                solveResult: preview.solveResult,
                isStaticAnalysis: session.instance.mode == .analysis,
                selectedSlotID: session.workingState.selectedSlotID,
                lockedComponentIDs: session.workingState.lockedComponentIDs,
                reduceMotion: reduceMotion
            )
            .frame(maxHeight: schematicMaxHeight)
            .frame(minHeight: 155)

            if !preview.liveMeasurements.isEmpty {
                liveMeasurementsRow
            }

            if let feedback = session.lastFeedback {
                DiagnosticBannerView(feedback: feedback)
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
                Spacer(minLength: 4)
            }

            if !adjustableSliders.isEmpty {
                VStack(spacing: ThemeTokens.spacingSM) {
                    ForEach(adjustableSliders, id: \.component.id) { item in
                        PrecisionSliderView(
                            spec: item.spec,
                            value: sliderCurrentValue(for: item.component, spec: item.spec),
                            isEnabled: !session.isCompleted,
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

            Button(action: onSubmit) {
                Text(session.currentStage.primaryButtonTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .padding(.top, 2)
            .padding(.bottom, isScrollable ? 0 : ThemeTokens.spacingMD)
            .accessibilityIdentifier("challenge.primaryActionButton")
        }
    }

    private var heroHeader: some View {
        VStack(spacing: 6) {
            Text(session.instance.topicTitle.uppercased())
                .circuitTypography(.screenTitle)
                .foregroundStyle(ThemeTokens.cream)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("challenge.topicTitle")

            Text(session.currentStage.objectiveText)
                .circuitTypography(.body)
                .foregroundStyle(ThemeTokens.cream.opacity(0.84))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("challenge.instructionText")
        }
        .frame(maxWidth: .infinity)
    }

    private var liveMeasurementsRow: some View {
        HStack(spacing: ThemeTokens.spacingSM) {
            ForEach(preview.liveMeasurements) { measurement in
                let valueWithUnit = measurement.formattedValue.hasSuffix(measurement.unit.rawValue)
                    ? measurement.formattedValue
                    : "\(measurement.formattedValue) \(measurement.unit.rawValue)"

                Text("\(measurement.label) = \(valueWithUnit)")
                    .circuitTypography(.monospacedReadout)
                    .foregroundStyle(ThemeTokens.signal)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(ThemeTokens.gameplayBackground.opacity(0.95))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(ThemeTokens.signal.opacity(0.88), lineWidth: 1.5)
                    )
                    .shadow(color: ThemeTokens.signal.opacity(0.18), radius: 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(measurement.label) = \(valueWithUnit)")
                    .accessibilityValue("\(measurement.formattedValue) \(measurement.unit.accessibilityName)")
                    .accessibilityIdentifier(
                        preview.liveMeasurements.count == 1
                            ? "challenge.liveReadoutPill"
                            : "challenge.liveReadoutPill.\(measurement.id)"
                    )
            }
        }
        .frame(maxWidth: .infinity)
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
