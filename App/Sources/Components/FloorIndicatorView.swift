import SwiftUI

/// Amber illuminated floor indicator pill (`01 ↑`) matching `01-elevator.png`.
public struct FloorIndicatorView: View {
    private let floorID: Int
    private let symbol: String

    public init(floorID: Int, symbol: String = "↑") {
        self.floorID = floorID
        self.symbol = symbol
    }

    private var formattedFloor: String {
        String(format: "%02d", max(1, floorID))
    }

    public var body: some View {
        HStack(spacing: ThemeTokens.spacingSM) {
            Text(formattedFloor)
            Text(symbol)
        }
        .circuitTypography(.monospacedIndicator)
        .foregroundStyle(ThemeTokens.displayAmber)
        .padding(.horizontal, 22)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ThemeTokens.indicatorPanelBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(ThemeTokens.mutedBrass.opacity(0.85), lineWidth: 1.5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Floor \(formattedFloor)")
        .accessibilityIdentifier("elevator.floorIndicator")
    }
}
