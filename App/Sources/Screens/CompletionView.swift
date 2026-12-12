import SwiftUI
import Circuit99Engine

/// Floor completion summary matching `04-completion.png` without ever claiming mastery.
public struct CompletionView: View {
    private let floorID: Int
    private let topicTitle: String
    private let stars: Int
    private let isAssisted: Bool
    private let workedSolution: WorkedSolution
    private let nextFloorAvailableInBuild: Bool
    private let nextFloorUnlockedNotice: String?
    private let onNextFloor: @MainActor () -> Void
    private let onReplay: @MainActor () -> Void
    private let onReturnToElevator: @MainActor () -> Void

    @State private var isShowingDetailedWork = false

    public init(
        floorID: Int,
        topicTitle: String,
        stars: Int,
        isAssisted: Bool,
        workedSolution: WorkedSolution,
        nextFloorAvailableInBuild: Bool,
        nextFloorUnlockedNotice: String?,
        onNextFloor: @escaping @MainActor () -> Void,
        onReplay: @escaping @MainActor () -> Void,
        onReturnToElevator: @escaping @MainActor () -> Void
    ) {
        self.floorID = floorID
        self.topicTitle = topicTitle
        self.stars = stars
        self.isAssisted = isAssisted
        self.workedSolution = workedSolution
        self.nextFloorAvailableInBuild = nextFloorAvailableInBuild
        self.nextFloorUnlockedNotice = nextFloorUnlockedNotice
        self.onNextFloor = onNextFloor
        self.onReplay = onReplay
        self.onReturnToElevator = onReturnToElevator
    }

    private var clampedStars: Int {
        min(max(stars, 1), 3)
    }

    private var paddedFloor: String {
        String(format: "%02d", max(1, floorID))
    }

    private var conceptBadgeText: String {
        let topic = topicTitle.uppercased()
        return isAssisted ? "\(topic) · ASSISTED COMPLETION" : "\(topic) · VERIFIED"
    }

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .elevator)

            GeometryReader { geometry in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: ThemeTokens.spacingMD) {
                        Spacer(minLength: ThemeTokens.spacingSM)

                        VStack(spacing: ThemeTokens.spacingXS) {
                            Text("FLOOR \(paddedFloor)")
                                .circuitTypography(.headerLabel, weight: .medium)
                                .foregroundStyle(ThemeTokens.mutedBrass)

                            Text("Cleared.")
                                .circuitTypography(.displayTitle)
                                .foregroundStyle(ThemeTokens.cream)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Floor \(paddedFloor) cleared")

                        starsRow
                            .padding(.vertical, ThemeTokens.spacingXS)

                        Text(conceptBadgeText)
                            .circuitTypography(.trackedCaption, weight: .medium)
                            .foregroundStyle(
                                isAssisted
                                    ? ThemeTokens.displayAmber.opacity(0.92)
                                    : ThemeTokens.cream.opacity(0.82)
                            )
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("completion.conceptBadge")

                        formulaCard

                        if let nextFloorUnlockedNotice, !nextFloorUnlockedNotice.isEmpty {
                            Text(nextFloorUnlockedNotice)
                                .circuitTypography(.subheadline)
                                .foregroundStyle(ThemeTokens.displayAmber)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, ThemeTokens.spacingMD)
                                .padding(.vertical, ThemeTokens.spacingXS)
                                .brassCardSurface(
                                    fillColor: ThemeTokens.diagnosticCardSurface,
                                    borderColor: ThemeTokens.displayAmber.opacity(0.55),
                                    cornerRadius: 10
                                )
                                .accessibilityIdentifier("completion.unlockNotice")
                        }

                        Spacer(minLength: ThemeTokens.spacingSM)

                        actionButtons
                    }
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.vertical, ThemeTokens.spacingMD)
                    .frame(minHeight: geometry.size.height)
                }
            }
        }
    }

    private var starsRow: some View {
        HStack(spacing: ThemeTokens.spacingMD) {
            ForEach(1...3, id: \.self) { index in
                Image(systemName: index <= clampedStars ? "star.fill" : "star")
                    .font(.system(size: 32, weight: .regular))
                    .foregroundStyle(
                        index <= clampedStars
                            ? ThemeTokens.brass
                            : ThemeTokens.mutedBrass.opacity(0.45)
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(clampedStars) of 3 stars earned")
        .accessibilityIdentifier("completion.starsRating")
    }

    private var formulaCard: some View {
        VStack(spacing: ThemeTokens.spacingSM) {
            Text(workedSolution.formula)
                .circuitTypography(.formulaDisplay)
                .foregroundStyle(ThemeTokens.cream)
                .multilineTextAlignment(.center)
                .padding(.top, 4)

            if !workedSolution.substitution.isEmpty || !workedSolution.meaning.isEmpty {
                Divider()
                    .overlay(ThemeTokens.mutedBrass.opacity(0.25))
            }

            if !workedSolution.substitution.isEmpty {
                Text(workedSolution.substitution)
                    .circuitTypography(.monospacedValue)
                    .foregroundStyle(ThemeTokens.brass)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !workedSolution.resultWithUnits.isEmpty,
               !workedSolution.substitution.contains(workedSolution.resultWithUnits) {
                Text(workedSolution.resultWithUnits)
                    .circuitTypography(.monospacedValue)
                    .foregroundStyle(ThemeTokens.signal)
                    .multilineTextAlignment(.center)
            }

            if !workedSolution.meaning.isEmpty {
                Text(workedSolution.meaning)
                    .circuitTypography(.body)
                    .foregroundStyle(ThemeTokens.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !workedSolution.detailedSteps.isEmpty {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isShowingDetailedWork.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(isShowingDetailedWork ? "HIDE WORK" : "SHOW WORK")
                        Image(systemName: isShowingDetailedWork ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .circuitTypography(.trackedCaption, weight: .semibold)
                    .foregroundStyle(ThemeTokens.mutedBrass)
                    .frame(minHeight: ThemeTokens.minimumTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("completion.showWorkButton")

                if isShowingDetailedWork {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(workedSolution.detailedSteps.enumerated()), id: \.offset) { idx, step in
                            Text("\(idx + 1). \(step)")
                                .circuitTypography(.subheadline)
                                .foregroundStyle(ThemeTokens.cream.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal, ThemeTokens.spacingMD)
        .padding(.vertical, ThemeTokens.spacingMD)
        .frame(maxWidth: .infinity)
        .brassCardSurface(
            fillColor: ThemeTokens.warmCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.36)
        )
        .accessibilityIdentifier("completion.formulaCard")
    }

    private var actionButtons: some View {
        VStack(spacing: ThemeTokens.spacingXS) {
            Button(action: onNextFloor) {
                Text("NEXT FLOOR ↑")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .disabled(!nextFloorAvailableInBuild)
            .accessibilityIdentifier("completion.nextFloorButton")
            .accessibilityHint(
                nextFloorAvailableInBuild
                    ? "Advances directly to the next floor"
                    : "Next floor is unlocked in The Tower and unavailable in this vertical slice"
            )

            Button(action: onReplay) {
                Text("REPLAY FLOOR")
            }
            .buttonStyle(SecondaryBrassButtonStyle(tintColor: ThemeTokens.cream.opacity(0.88)))
            .accessibilityIdentifier("completion.replayButton")

            Button(action: onReturnToElevator) {
                Text("RETURN TO ELEVATOR")
            }
            .buttonStyle(SecondaryBrassButtonStyle(tintColor: ThemeTokens.secondaryText))
            .accessibilityIdentifier("completion.elevatorButton")
        }
    }
}
