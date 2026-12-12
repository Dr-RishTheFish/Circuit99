import SwiftUI
import Circuit99Engine

/// Minimal dark instrument tray displaying replacement options for a selected schematic slot.
public struct ComponentTrayView: View {
    private let slotLabel: String
    private let options: [SlotPartOption]
    private let selectedOptionID: String?
    private let isEnabled: Bool
    private let compactLayout: Bool
    private let onSelectOption: @MainActor (SlotPartOption) -> Void

    public init(
        slotLabel: String,
        options: [SlotPartOption],
        selectedOptionID: String?,
        isEnabled: Bool = true,
        compactLayout: Bool = false,
        onSelectOption: @escaping @MainActor (SlotPartOption) -> Void
    ) {
        self.slotLabel = slotLabel
        self.options = options
        self.selectedOptionID = selectedOptionID
        self.isEnabled = isEnabled
        self.compactLayout = compactLayout
        self.onSelectOption = onSelectOption
    }

    private var activeOptionLabel: String? {
        guard let selectedOptionID else { return nil }
        return options.first { $0.id == selectedOptionID }?.label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compactLayout ? 6 : ThemeTokens.spacingSM) {
            HStack(spacing: ThemeTokens.spacingXS) {
                Circle()
                    .fill(ThemeTokens.brass)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)

                Text(slotLabel.uppercased())
                    .circuitTypography(.trackedCaption, weight: .semibold)
                    .foregroundStyle(ThemeTokens.mutedBrass)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: ThemeTokens.spacingXS)

                if let activeOptionLabel {
                    Text(activeOptionLabel)
                        .circuitTypography(.monospacedValue, weight: .medium)
                        .foregroundStyle(ThemeTokens.brass)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("tray.activeValue")
                }
            }

            TrayFlowLayout(horizontalSpacing: ThemeTokens.spacingXS, verticalSpacing: ThemeTokens.spacingXS) {
                ForEach(options) { option in
                    let isSelected = option.id == selectedOptionID
                    Button {
                        guard isEnabled else { return }
                        onSelectOption(option)
                    } label: {
                        HStack(spacing: 6) {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(ThemeTokens.brass)
                            }

                            Text(option.label)
                                .circuitTypography(
                                    .monospacedValue,
                                    weight: isSelected ? .semibold : .medium
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(
                            isSelected
                                ? ThemeTokens.cream
                                : ThemeTokens.cream.opacity(0.84)
                        )
                        .padding(.horizontal, 14)
                        .frame(
                            minWidth: ThemeTokens.minimumTouchTarget,
                            minHeight: ThemeTokens.minimumTouchTarget
                        )
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    isSelected
                                        ? ThemeTokens.brass.opacity(0.18)
                                        : ThemeTokens.gameplayBackground.opacity(0.85)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    isSelected
                                        ? ThemeTokens.brass
                                        : ThemeTokens.mutedBrass.opacity(0.32),
                                    lineWidth: isSelected ? 1.5 : 1.0
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(TrayOptionButtonStyle())
                    .disabled(!isEnabled)
                    .accessibilityIdentifier("tray.option.\(option.id)")
                    .accessibilityLabel(option.label)
                    .accessibilityValue(isSelected ? "Selected" : "Available")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(compactLayout ? 8 : ThemeTokens.spacingSM)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brassCardSurface(
            fillColor: ThemeTokens.gameplayCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.42),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
        .opacity(isEnabled ? 1.0 : 0.65)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("challenge.componentTray")
    }
}

private struct TrayOptionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1.0)
            .opacity(configuration.isPressed && isEnabled ? 0.82 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Wrapping horizontal flow layout so discrete component options never hide behind horizontal scroll.
private struct TrayFlowLayout: Layout {
    let horizontalSpacing: CGFloat
    let verticalSpacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = computeRows(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = rows.enumerated().reduce(CGFloat(0)) { partial, entry in
            let rowHeight = entry.element.map(\.size.height).max() ?? 0
            let gap = entry.offset > 0 ? verticalSpacing : 0
            return partial + gap + rowHeight
        }
        let maxRowWidth = rows.map { row in
            let widths = row.map(\.size.width).reduce(0, +)
            let gaps = horizontalSpacing * CGFloat(max(0, row.count - 1))
            return widths + gaps
        }.max() ?? 0

        let resolvedWidth = maxWidth.isFinite ? maxWidth : maxRowWidth
        return CGSize(width: resolvedWidth, height: totalHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var currentY = bounds.minY

        for row in rows {
            let rowHeight = row.map(\.size.height).max() ?? 0
            var currentX = bounds.minX

            for item in row {
                let itemProposal = ProposedViewSize(
                    width: min(item.size.width, bounds.width),
                    height: rowHeight
                )
                subviews[item.index].place(
                    at: CGPoint(x: currentX, y: currentY),
                    anchor: .topLeading,
                    proposal: itemProposal
                )
                currentX += item.size.width + horizontalSpacing
            }

            currentY += rowHeight + verticalSpacing
        }
    }

    private func computeRows(
        maxWidth: CGFloat,
        subviews: Subviews
    ) -> [[(index: Int, size: CGSize)]] {
        guard !subviews.isEmpty else { return [] }

        var rows: [[(index: Int, size: CGSize)]] = []
        var currentRow: [(index: Int, size: CGSize)] = []
        var currentRowWidth: CGFloat = 0

        for (index, subview) in subviews.enumerated() {
            var measured = subview.sizeThatFits(.unspecified)
            if maxWidth.isFinite && measured.width > maxWidth {
                measured = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }

            let candidateWidth = currentRow.isEmpty
                ? measured.width
                : currentRowWidth + horizontalSpacing + measured.width

            if !currentRow.isEmpty && maxWidth.isFinite && candidateWidth > maxWidth {
                rows.append(currentRow)
                currentRow = [(index, measured)]
                currentRowWidth = measured.width
            } else {
                currentRow.append((index, measured))
                currentRowWidth = candidateWidth
            }
        }

        if !currentRow.isEmpty {
            rows.append(currentRow)
        }
        return rows
    }
}
