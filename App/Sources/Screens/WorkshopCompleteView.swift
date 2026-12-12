import SwiftUI
import Circuit99Engine

/// Finale summary screen presented after clearing Floor 10 without claiming engineering mastery or linking Floor 11.
public struct WorkshopCompleteView: View {
    private let floorsClearedCount: Int
    private let totalBestStars: Int
    private let maxStars: Int
    private let conceptSummaries: [(floorID: Int, topic: String, formula: String)]
    private let onReturnToElevator: @MainActor () -> Void
    private let onOpenDirectory: @MainActor () -> Void

    public init(
        floorsClearedCount: Int,
        totalBestStars: Int,
        maxStars: Int,
        conceptSummaries: [(floorID: Int, topic: String, formula: String)],
        onReturnToElevator: @escaping @MainActor () -> Void,
        onOpenDirectory: @escaping @MainActor () -> Void
    ) {
        self.floorsClearedCount = floorsClearedCount
        self.totalBestStars = totalBestStars
        self.maxStars = maxStars
        self.conceptSummaries = conceptSummaries
        self.onReturnToElevator = onReturnToElevator
        self.onOpenDirectory = onOpenDirectory
    }

    private var floorsClearedText: String {
        "\(floorsClearedCount) / \(ProgressionState.prototypePlayableCap) FLOORS CLEARED"
    }

    private var starsEarnedText: String {
        "\(totalBestStars) / \(maxStars) STARS"
    }

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .elevator)

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: ThemeTokens.spacingMD) {
                        headerSection
                            .padding(.top, ThemeTokens.spacingMD)

                        summaryMetricsBar

                        conceptSummaryCard
                    }
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.bottom, ThemeTokens.spacingLG)
                }

                bottomActionDock
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.top, ThemeTokens.spacingSM)
                    .padding(.bottom, ThemeTokens.spacingMD)
                    .background(
                        ThemeTokens.elevatorBackground.opacity(0.96)
                            .overlay(alignment: .top) {
                                Rectangle()
                                    .fill(ThemeTokens.mutedBrass.opacity(0.22))
                                    .frame(height: 1)
                            }
                            .ignoresSafeArea(edges: .bottom)
                    )
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: ThemeTokens.spacingXS) {
            Text("FLOOR 10")
                .circuitTypography(.headerLabel, weight: .medium)
                .foregroundStyle(ThemeTokens.mutedBrass)

            Text("Workshop Complete.")
                .circuitTypography(.displayTitle)
                .foregroundStyle(ThemeTokens.cream)
                .multilineTextAlignment(.center)

            Text("INITIAL DC SECTORS RESTORED")
                .circuitTypography(.trackedCaption, weight: .medium)
                .foregroundStyle(ThemeTokens.signal.opacity(0.9))
                .multilineTextAlignment(.center)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
    }

    private var summaryMetricsBar: some View {
        HStack(spacing: ThemeTokens.spacingSM) {
            VStack(spacing: 4) {
                Image(systemName: "checkmark.seal")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(ThemeTokens.signal)
                    .accessibilityHidden(true)

                Text(floorsClearedText)
                    .circuitTypography(.trackedCaption, weight: .semibold)
                    .foregroundStyle(ThemeTokens.cream)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("workshop.floorsClearedLabel")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, ThemeTokens.spacingSM)
            .padding(.horizontal, ThemeTokens.spacingXS)

            Rectangle()
                .fill(ThemeTokens.mutedBrass.opacity(0.28))
                .frame(width: 1, height: 36)

            VStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(ThemeTokens.brass)
                    .accessibilityHidden(true)

                Text(starsEarnedText)
                    .circuitTypography(.trackedCaption, weight: .semibold)
                    .foregroundStyle(ThemeTokens.brass)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("workshop.starsLabel")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, ThemeTokens.spacingSM)
            .padding(.horizontal, ThemeTokens.spacingXS)
        }
        .brassCardSurface(
            fillColor: ThemeTokens.warmCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.36),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
    }

    private var conceptSummaryCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CONCEPT SUMMARY")
                .circuitTypography(.trackedCaption, weight: .semibold)
                .foregroundStyle(ThemeTokens.mutedBrass)
                .padding(.horizontal, ThemeTokens.spacingMD)
                .padding(.vertical, ThemeTokens.spacingSM)

            Divider()
                .overlay(ThemeTokens.mutedBrass.opacity(0.25))

            if conceptSummaries.isEmpty {
                Text("Floors 01–10 verified across core DC circuit relationships.")
                    .circuitTypography(.subheadline)
                    .foregroundStyle(ThemeTokens.secondaryText)
                    .padding(ThemeTokens.spacingMD)
            } else {
                ForEach(Array(conceptSummaries.enumerated()), id: \.offset) { offset, entry in
                    let paddedFloor = String(format: "%02d", max(1, entry.floorID))
                    HStack(alignment: .firstTextBaseline, spacing: ThemeTokens.spacingSM) {
                        Text(paddedFloor)
                            .circuitTypography(.monospacedValue, weight: .medium)
                            .foregroundStyle(ThemeTokens.mutedBrass)
                            .frame(minWidth: 24, alignment: .leading)

                        Text(entry.topic)
                            .circuitTypography(.subheadline, weight: .medium)
                            .foregroundStyle(ThemeTokens.cream)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: ThemeTokens.spacingXS)

                        Text(entry.formula)
                            .circuitTypography(.monospacedValue)
                            .foregroundStyle(ThemeTokens.brass)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, ThemeTokens.spacingMD)
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Floor \(paddedFloor), \(entry.topic), \(entry.formula)")
                    .accessibilityIdentifier("workshop.conceptRow.\(paddedFloor)")

                    if offset < conceptSummaries.count - 1 {
                        Divider()
                            .overlay(ThemeTokens.mutedBrass.opacity(0.16))
                            .padding(.horizontal, ThemeTokens.spacingMD)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brassCardSurface(
            fillColor: ThemeTokens.warmCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.36),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
        .accessibilityIdentifier("workshop.conceptSummaryCard")
    }

    private var bottomActionDock: some View {
        VStack(spacing: ThemeTokens.spacingXS) {
            Button(action: onReturnToElevator) {
                Text("RETURN TO ELEVATOR")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .accessibilityIdentifier("workshop.elevatorButton")

            Button(action: onOpenDirectory) {
                Text("REPLAY IN TOWER DIRECTORY")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryBrassButtonStyle(tintColor: ThemeTokens.cream.opacity(0.88)))
            .accessibilityIdentifier("workshop.directoryButton")
        }
    }
}
