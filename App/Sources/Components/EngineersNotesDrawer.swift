import SwiftUI
import Circuit99Engine

/// Collapsible Engineer's Notes hint drawer with 3 tier dots and optional assisted completion action.
public struct EngineersNotesDrawer: View {
    private let hints: [HintTier]
    private let highestTierRevealed: Int
    private let isOpen: Bool
    private let shouldOfferAssistedSolution: Bool
    private let isAssisted: Bool
    private let reduceMotion: Bool
    private let onToggle: @MainActor () -> Void
    private let onRevealNextHint: @MainActor () -> Void
    private let onApplyAssistedSolution: @MainActor () -> Void

    public init(
        hints: [HintTier],
        highestTierRevealed: Int,
        isOpen: Bool,
        shouldOfferAssistedSolution: Bool,
        isAssisted: Bool,
        reduceMotion: Bool = false,
        onToggle: @escaping @MainActor () -> Void,
        onRevealNextHint: @escaping @MainActor () -> Void,
        onApplyAssistedSolution: @escaping @MainActor () -> Void
    ) {
        self.hints = hints.sorted { $0.tier < $1.tier }
        self.highestTierRevealed = highestTierRevealed
        self.isOpen = isOpen
        self.shouldOfferAssistedSolution = shouldOfferAssistedSolution
        self.isAssisted = isAssisted
        self.reduceMotion = reduceMotion
        self.onToggle = onToggle
        self.onRevealNextHint = onRevealNextHint
        self.onApplyAssistedSolution = onApplyAssistedSolution
    }

    private var revealedHints: [HintTier] {
        hints.filter { $0.tier <= highestTierRevealed }
    }

    private var totalTierCount: Int {
        max(3, hints.count)
    }

    private var hasMoreHints: Bool {
        hints.contains { $0.tier > highestTierRevealed }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                if reduceMotion {
                    onToggle()
                } else {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        onToggle()
                    }
                }
            }) {
                HStack(spacing: ThemeTokens.spacingSM) {
                    Image(systemName: "text.book.closed")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(ThemeTokens.brass)

                    Text("ENGINEER'S NOTES")
                        .circuitTypography(.trackedCaption, weight: .semibold)
                        .foregroundStyle(ThemeTokens.cream)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    Spacer(minLength: ThemeTokens.spacingXS)

                    Text("HINT")
                        .circuitTypography(.trackedCaption, weight: .semibold)
                        .foregroundStyle(ThemeTokens.mutedBrass)
                        .lineLimit(1)
                        .fixedSize()

                    HStack(spacing: 5) {
                        ForEach(1...totalTierCount, id: \.self) { tier in
                            Circle()
                                .fill(tier <= highestTierRevealed ? ThemeTokens.brass : ThemeTokens.inactiveComponent)
                                .frame(width: 7, height: 7)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            tier <= highestTierRevealed
                                                ? ThemeTokens.brass
                                                : ThemeTokens.mutedBrass.opacity(0.45),
                                            lineWidth: 0.75
                                        )
                                )
                        }
                    }
                    .accessibilityHidden(true)

                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ThemeTokens.mutedBrass)
                }
                .padding(.horizontal, ThemeTokens.spacingMD)
                .frame(minHeight: ThemeTokens.minimumTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("challenge.hintToggleButton")
            .accessibilityLabel("Engineer's Notes")
            .accessibilityValue(
                "\(highestTierRevealed) of \(totalTierCount) hints revealed, \(isOpen ? "expanded" : "collapsed")"
            )

            if isOpen {
                Divider()
                    .overlay(ThemeTokens.mutedBrass.opacity(0.25))

                VStack(alignment: .leading, spacing: ThemeTokens.spacingSM) {
                    if revealedHints.isEmpty {
                        Text("Inspect progressive notes on demand. Reopening unlocked notes never penalizes your rating.")
                            .circuitTypography(.subheadline)
                            .foregroundStyle(ThemeTokens.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(revealedHints) { hint in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("TIER 0\(hint.tier) · \(hint.title.uppercased())")
                                    .circuitTypography(.trackedCaption, weight: .semibold)
                                    .foregroundStyle(ThemeTokens.mutedBrass)

                                Text(hint.body)
                                    .circuitTypography(.body)
                                    .foregroundStyle(ThemeTokens.cream.opacity(0.94))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                        }
                    }

                    if hasMoreHints {
                        Button(action: onRevealNextHint) {
                            HStack(spacing: ThemeTokens.spacingXS) {
                                Image(systemName: "lightbulb")
                                    .font(.system(size: 13, weight: .medium))
                                Text("REVEAL NEXT HINT")
                            }
                            .circuitTypography(.trackedCaption, weight: .semibold)
                            .foregroundStyle(ThemeTokens.brass)
                            .frame(maxWidth: .infinity, minHeight: ThemeTokens.minimumTouchTarget)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(ThemeTokens.brass.opacity(0.65), lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("challenge.revealHintButton")
                    }

                    if shouldOfferAssistedSolution {
                        VStack(alignment: .leading, spacing: 6) {
                            Button(action: onApplyAssistedSolution) {
                                HStack(spacing: ThemeTokens.spacingXS) {
                                    Image(systemName: "wrench.and.screwdriver")
                                        .font(.system(size: 13, weight: .medium))
                                    Text("SHOW SOLUTION (ASSISTED)")
                                }
                                .circuitTypography(.trackedCaption, weight: .semibold)
                                .foregroundStyle(ThemeTokens.displayAmber)
                                .frame(maxWidth: .infinity, minHeight: ThemeTokens.minimumTouchTarget)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(ThemeTokens.displayAmber.opacity(0.6), lineWidth: 1)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("challenge.showSolutionButton")

                            Text("Applies a valid configuration so you can inspect the solved circuit and advance.")
                                .circuitTypography(.subheadline)
                                .foregroundStyle(ThemeTokens.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else if isAssisted {
                        Text("Assisted solution applied. Energize or verify to inspect the worked summary.")
                            .circuitTypography(.subheadline)
                            .foregroundStyle(ThemeTokens.displayAmber.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(ThemeTokens.spacingMD)
            }
        }
        .brassCardSurface(
            fillColor: ThemeTokens.gameplayCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.45),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
    }
}
