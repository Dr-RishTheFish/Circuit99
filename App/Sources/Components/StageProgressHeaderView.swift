import SwiftUI

/// Discreet multi-stage header showing stage count, title, and segmented status pills.
public struct StageProgressHeaderView: View {
    private let currentStageIndex: Int
    private let totalStages: Int
    private let stageTitle: String
    private let completedStageIndices: Set<Int>

    public init(
        currentStageIndex: Int,
        totalStages: Int,
        stageTitle: String,
        completedStageIndices: Set<Int>
    ) {
        self.currentStageIndex = currentStageIndex
        self.totalStages = totalStages
        self.stageTitle = stageTitle
        self.completedStageIndices = completedStageIndices
    }

    private var safeTotalStages: Int {
        max(1, totalStages)
    }

    private var safeCurrentIndex: Int {
        min(max(0, currentStageIndex), safeTotalStages - 1)
    }

    private var formattedHeaderText: String {
        let currentText = String(format: "%02d", safeCurrentIndex + 1)
        let totalText = String(format: "%02d", safeTotalStages)
        let trimmedTitle = stageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty {
            return "STAGE \(currentText) OF \(totalText)"
        }
        return "STAGE \(currentText) OF \(totalText) · \(trimmedTitle.uppercased())"
    }

    private var completedCount: Int {
        (0..<safeTotalStages).filter { completedStageIndices.contains($0) }.count
    }

    public var body: some View {
        VStack(spacing: 6) {
            Text(formattedHeaderText)
                .circuitTypography(.trackedCaption, weight: .semibold)
                .foregroundStyle(ThemeTokens.brass)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityIdentifier("challenge.stageProgressLabel")

            HStack(spacing: 6) {
                ForEach(0..<safeTotalStages, id: \.self) { index in
                    stageSegment(for: index)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Stage progress")
            .accessibilityValue(
                "Stage \(safeCurrentIndex + 1) of \(safeTotalStages), \(completedCount) completed"
            )
            .accessibilityIdentifier("challenge.stageProgressBar")
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("challenge.stageProgress")
    }

    @ViewBuilder
    private func stageSegment(for index: Int) -> some View {
        let state = segmentState(for: index)

        Capsule(style: .continuous)
            .fill(segmentFill(for: state))
            .frame(maxWidth: .infinity)
            .frame(height: state == .active ? 6 : 5)
            .overlay {
                if state == .upcoming {
                    Capsule(style: .continuous)
                        .strokeBorder(ThemeTokens.mutedBrass.opacity(0.24), lineWidth: 0.75)
                } else if state == .active {
                    Capsule(style: .continuous)
                        .strokeBorder(ThemeTokens.brassHighlight.opacity(0.65), lineWidth: 0.75)
                }
            }
    }

    private enum SegmentState {
        case completed
        case active
        case upcoming
    }

    private func segmentState(for index: Int) -> SegmentState {
        if completedStageIndices.contains(index) {
            return .completed
        }
        if index == safeCurrentIndex {
            return .active
        }
        return .upcoming
    }

    private func segmentFill(for state: SegmentState) -> Color {
        switch state {
        case .completed: ThemeTokens.signal
        case .active: ThemeTokens.brass
        case .upcoming: ThemeTokens.inactiveComponent
        }
    }
}
