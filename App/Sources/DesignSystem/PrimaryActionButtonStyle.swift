import SwiftUI

/// Primary solid brushed-brass button style (`ASCEND`, `RESTORE POWER`, `NEXT FLOOR ↑`).
public struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let minHeight: CGFloat
    private let cornerRadius: CGFloat

    public init(
        minHeight: CGFloat = ThemeTokens.primaryButtonHeight,
        cornerRadius: CGFloat = ThemeTokens.cornerRadius
    ) {
        self.minHeight = minHeight
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .circuitTypography(.buttonLabel, weight: .bold)
            .foregroundStyle(
                isEnabled
                    ? ThemeTokens.obsidianInk
                    : ThemeTokens.obsidianInk.opacity(0.55)
            )
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .padding(.horizontal, ThemeTokens.spacingMD)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                ThemeTokens.brassHighlight.opacity(isEnabled ? 0.96 : 0.35),
                                ThemeTokens.brass.opacity(isEnabled ? 1.0 : 0.35)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        ThemeTokens.cream.opacity(isEnabled ? 0.25 : 0.08),
                        lineWidth: 1
                    )
            )
            .opacity(configuration.isPressed && isEnabled ? 0.86 : 1.0)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.988 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// Restrained secondary outline/text button style (`>= 44 pt` minimum touch target).
public struct SecondaryBrassButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let showsBorder: Bool
    private let tintColor: Color

    public init(
        showsBorder: Bool = false,
        tintColor: Color = ThemeTokens.cream.opacity(0.88)
    ) {
        self.showsBorder = showsBorder
        self.tintColor = tintColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .circuitTypography(.secondaryActionLabel)
            .foregroundStyle(isEnabled ? tintColor : ThemeTokens.secondaryText.opacity(0.45))
            .frame(minHeight: ThemeTokens.minimumTouchTarget)
            .padding(.horizontal, ThemeTokens.spacingMD)
            .background {
                if showsBorder {
                    RoundedRectangle(cornerRadius: ThemeTokens.cornerRadius, style: .continuous)
                        .strokeBorder(
                            (isEnabled ? ThemeTokens.mutedBrass : ThemeTokens.inactiveComponent).opacity(0.65),
                            lineWidth: 1
                        )
                }
            }
            .contentShape(Rectangle())
            .opacity(configuration.isPressed && isEnabled ? 0.65 : 1.0)
    }
}

/// Discreet 44x44 minimum touch-target button style for header triggers (Directory, Settings, Close).
public struct MutedHeaderIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let tintColor: Color

    public init(tintColor: Color = ThemeTokens.mutedBrass) {
        self.tintColor = tintColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(isEnabled ? tintColor : tintColor.opacity(0.35))
            .frame(
                minWidth: ThemeTokens.minimumTouchTarget,
                minHeight: ThemeTokens.minimumTouchTarget
            )
            .contentShape(Rectangle())
            .opacity(configuration.isPressed && isEnabled ? 0.6 : 1.0)
    }
}
