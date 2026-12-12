import SwiftUI
import Circuit99Engine

/// Compact benchtop numeric instrument keypad with amber `#FFB454` readout and fixed unit badge.
public struct InstrumentKeypadView: View {
    private let input: String
    private let unit: EngineeringUnit
    private let allowsSign: Bool
    private let isEnabled: Bool
    private let compactLayout: Bool
    private let roundingHint: String?
    private let onInputChange: @MainActor (String) -> Void
    private let onKeyTapFeedback: (@MainActor () -> Void)?

    @ScaledMetric(relativeTo: .title3) private var keyHeight: CGFloat = 44

    public init(
        input: String,
        unit: EngineeringUnit,
        allowsSign: Bool,
        isEnabled: Bool = true,
        compactLayout: Bool = false,
        roundingHint: String? = nil,
        onInputChange: @escaping @MainActor (String) -> Void,
        onKeyTapFeedback: (@MainActor () -> Void)? = nil
    ) {
        self.input = input
        self.unit = unit
        self.allowsSign = allowsSign
        self.isEnabled = isEnabled
        self.compactLayout = compactLayout
        self.roundingHint = roundingHint
        self.onInputChange = onInputChange
        self.onKeyTapFeedback = onKeyTapFeedback
    }

    private var effectiveKeyHeight: CGFloat {
        if compactLayout {
            return min(max(keyHeight, ThemeTokens.minimumTouchTarget), 46)
        }
        return min(max(keyHeight, ThemeTokens.minimumTouchTarget), 56)
    }

    private var keySpacing: CGFloat {
        compactLayout ? 4 : 6
    }

    private var displayedValueText: String {
        input.isEmpty ? "0" : input
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compactLayout ? 4 : ThemeTokens.spacingXS) {
            readoutBox

            if let roundingHint, !roundingHint.isEmpty {
                Text(roundingHint)
                    .circuitTypography(.subheadline)
                    .foregroundStyle(ThemeTokens.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
                    .accessibilityIdentifier("keypad.roundingHint")
            }

            keyGrid
        }
        .padding(compactLayout ? 6 : 10)
        .brassCardSurface(
            fillColor: ThemeTokens.gameplayCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.38),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
        .opacity(isEnabled ? 1.0 : 0.65)
    }

    private var readoutBox: some View {
        HStack(spacing: ThemeTokens.spacingSM) {
            Text(displayedValueText)
                .circuitTypography(.monospacedReadout, weight: .medium)
                .foregroundStyle(
                    input.isEmpty
                        ? ThemeTokens.displayAmber.opacity(0.36)
                        : ThemeTokens.displayAmber
                )
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Rectangle()
                .fill(ThemeTokens.mutedBrass.opacity(0.32))
                .frame(width: 1, height: 22)

            Text(unit.rawValue)
                .circuitTypography(.monospacedValue, weight: .semibold)
                .foregroundStyle(ThemeTokens.cream.opacity(0.92))
                .frame(minWidth: 26, alignment: .center)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(ThemeTokens.warmCardSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(ThemeTokens.mutedBrass.opacity(0.35), lineWidth: 1)
                )
        }
        .padding(.horizontal, ThemeTokens.spacingSM)
        .frame(minHeight: ThemeTokens.minimumTouchTarget)
        .padding(.vertical, compactLayout ? 0 : 4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ThemeTokens.indicatorPanelBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    input.isEmpty
                        ? ThemeTokens.mutedBrass.opacity(0.45)
                        : ThemeTokens.displayAmber.opacity(0.55),
                    lineWidth: 1.25
                )
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(displayedValueText) \(unit.rawValue)")
        .accessibilityValue(
            input.isEmpty
                ? "Empty, \(unit.accessibilityName)"
                : "\(input) \(unit.accessibilityName)"
        )
        .accessibilityIdentifier("keypad.readout")
    }

    private var keyGrid: some View {
        let rowHeight = effectiveKeyHeight
        let doubleKeyHeight = rowHeight * 2 + keySpacing
        let totalGridHeight = rowHeight * 4 + keySpacing * 3

        return GeometryReader { geometry in
            let totalHorizontalSpacing = keySpacing * 3
            let columnWidth = max(
                ThemeTokens.minimumTouchTarget,
                (geometry.size.width - totalHorizontalSpacing) / 4
            )
            let leftSectionWidth = columnWidth * 3 + keySpacing * 2

            HStack(spacing: keySpacing) {
                VStack(spacing: keySpacing) {
                    digitRow(["1", "2", "3"], width: columnWidth, height: rowHeight)
                    digitRow(["4", "5", "6"], width: columnWidth, height: rowHeight)
                    digitRow(["7", "8", "9"], width: columnWidth, height: rowHeight)

                    HStack(spacing: keySpacing) {
                        signKey(width: columnWidth, height: rowHeight)
                        digitKey("0", width: columnWidth, height: rowHeight)
                        decimalKey(width: columnWidth, height: rowHeight)
                    }
                }
                .frame(width: leftSectionWidth)

                VStack(spacing: keySpacing) {
                    backspaceKey(width: columnWidth, height: doubleKeyHeight)
                    clearKey(width: columnWidth, height: doubleKeyHeight)
                }
                .frame(width: columnWidth)
            }
        }
        .frame(height: totalGridHeight)
    }

    private func digitRow(_ digits: [String], width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: keySpacing) {
            ForEach(digits, id: \.self) { digit in
                digitKey(digit, width: width, height: height)
            }
        }
    }

    private func digitKey(_ digit: String, width: CGFloat, height: CGFloat) -> some View {
        Button {
            applyTransform { NumericalInputParser.appendingDigit(Character(digit), to: $0) }
        } label: {
            Text(digit)
                .circuitTypography(.monospacedValue, weight: .medium)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: width, height: height)
        }
        .buttonStyle(KeypadKeyButtonStyle(role: .digit))
        .disabled(!isEnabled)
        .accessibilityIdentifier("keypad.digit.\(digit)")
        .accessibilityLabel(digit)
    }

    private func decimalKey(width: CGFloat, height: CGFloat) -> some View {
        Button {
            applyTransform { NumericalInputParser.appendingDecimalPoint(to: $0) }
        } label: {
            Text(".")
                .circuitTypography(.monospacedValue, weight: .semibold)
                .lineLimit(1)
                .frame(width: width, height: height)
        }
        .buttonStyle(KeypadKeyButtonStyle(role: .digit))
        .disabled(!isEnabled)
        .accessibilityIdentifier("keypad.decimal")
        .accessibilityLabel("Decimal point")
    }

    private func signKey(width: CGFloat, height: CGFloat) -> some View {
        Button {
            applyTransform { NumericalInputParser.togglingSign(of: $0) }
        } label: {
            Text("±")
                .circuitTypography(.monospacedValue, weight: .medium)
                .lineLimit(1)
                .frame(width: width, height: height)
        }
        .buttonStyle(KeypadKeyButtonStyle(role: .sign(isSupported: allowsSign)))
        .disabled(!isEnabled || !allowsSign)
        .accessibilityIdentifier("keypad.sign")
        .accessibilityLabel("Toggle sign")
        .accessibilityHint(
            allowsSign
                ? "Toggles negative sign"
                : "Sign entry is not used for this measurement"
        )
    }

    private func backspaceKey(width: CGFloat, height: CGFloat) -> some View {
        Button {
            applyTransform { NumericalInputParser.deletingLastCharacter(from: $0) }
        } label: {
            Image(systemName: "delete.left")
                .font(.system(size: 17, weight: .medium))
                .frame(width: width, height: height)
        }
        .buttonStyle(KeypadKeyButtonStyle(role: .action(isClear: false)))
        .disabled(!isEnabled)
        .accessibilityIdentifier("keypad.backspace")
        .accessibilityLabel("Backspace")
    }

    private func clearKey(width: CGFloat, height: CGFloat) -> some View {
        Button {
            applyTransform { _ in "" }
        } label: {
            Text("CLR")
                .circuitTypography(.trackedCaption, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: width, height: height)
        }
        .buttonStyle(KeypadKeyButtonStyle(role: .action(isClear: true)))
        .disabled(!isEnabled)
        .accessibilityIdentifier("keypad.clear")
        .accessibilityLabel("Clear")
    }

    private func applyTransform(_ transform: (String) -> String) {
        guard isEnabled else { return }
        let updated = transform(input)
        onInputChange(updated)
        onKeyTapFeedback?()
    }
}

private enum KeypadKeyRole {
    case digit
    case sign(isSupported: Bool)
    case action(isClear: Bool)
}

private struct KeypadKeyButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let role: KeypadKeyRole

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foregroundColor)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(backgroundColor(isPressed: configuration.isPressed))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .scaleEffect(configuration.isPressed && isEnabled ? 0.96 : 1.0)
            .opacity(configuration.isPressed && isEnabled ? 0.85 : 1.0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var foregroundColor: Color {
        switch role {
        case .digit:
            return isEnabled ? ThemeTokens.cream : ThemeTokens.secondaryText.opacity(0.42)
        case .sign(let isSupported):
            return (isEnabled && isSupported)
                ? ThemeTokens.cream
                : ThemeTokens.secondaryText.opacity(0.30)
        case .action(let isClear):
            guard isEnabled else {
                return ThemeTokens.secondaryText.opacity(0.42)
            }
            return isClear ? ThemeTokens.displayAmber.opacity(0.92) : ThemeTokens.brass
        }
    }

    private func backgroundColor(isPressed: Bool) -> Color {
        switch role {
        case .digit:
            let base = Color(hex: 0x1A2333)
            return isPressed && isEnabled ? base.opacity(0.75) : base
        case .sign(let isSupported):
            if !isSupported {
                return ThemeTokens.inactiveComponent.opacity(0.28)
            }
            let base = Color(hex: 0x1A2333)
            return isPressed && isEnabled ? base.opacity(0.75) : base
        case .action:
            let base = ThemeTokens.warmCardSurface
            return isPressed && isEnabled ? base.opacity(0.72) : base
        }
    }

    private var borderColor: Color {
        switch role {
        case .digit:
            return isEnabled
                ? ThemeTokens.mutedBrass.opacity(0.30)
                : ThemeTokens.inactiveComponent.opacity(0.45)
        case .sign(let isSupported):
            return (isEnabled && isSupported)
                ? ThemeTokens.mutedBrass.opacity(0.30)
                : ThemeTokens.inactiveComponent.opacity(0.40)
        case .action(let isClear):
            guard isEnabled else {
                return ThemeTokens.inactiveComponent.opacity(0.45)
            }
            return isClear
                ? ThemeTokens.displayAmber.opacity(0.38)
                : ThemeTokens.mutedBrass.opacity(0.42)
        }
    }
}
