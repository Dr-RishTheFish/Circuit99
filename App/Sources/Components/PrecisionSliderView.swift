import SwiftUI
import Circuit99Engine

/// Stepped precision slider matching the `#7CE0BA` active track and `#F1E3C3` thumb in `03-ohms-law.png`.
public struct PrecisionSliderView: View {
    private let label: String
    private let minValue: Double
    private let maxValue: Double
    private let step: Double
    private let value: Double
    private let unit: EngineeringUnit
    private let isEnabled: Bool
    private let compactSpacing: Bool
    private let onChange: @MainActor (Double) -> Void

    @State private var isDragging = false

    public init(
        spec: SliderParameterSpec,
        value: Double,
        isEnabled: Bool = true,
        compactSpacing: Bool = false,
        onChange: @escaping @MainActor (Double) -> Void
    ) {
        self.label = spec.label
        self.minValue = spec.minValue
        self.maxValue = spec.maxValue
        self.step = spec.step
        self.value = value
        self.unit = spec.unit
        self.isEnabled = isEnabled
        self.compactSpacing = compactSpacing
        self.onChange = onChange
    }

    public init(
        label: String,
        minValue: Double,
        maxValue: Double,
        step: Double,
        value: Double,
        unit: EngineeringUnit,
        isEnabled: Bool = true,
        compactSpacing: Bool = false,
        onChange: @escaping @MainActor (Double) -> Void
    ) {
        self.label = label
        self.minValue = minValue
        self.maxValue = maxValue
        self.step = step
        self.value = value
        self.unit = unit
        self.isEnabled = isEnabled
        self.compactSpacing = compactSpacing
        self.onChange = onChange
    }

    private var clampedValue: Double {
        min(max(value, minValue), maxValue)
    }

    private var normalizedFraction: CGFloat {
        let span = maxValue - minValue
        guard span > 0 else { return 0 }
        return CGFloat(min(max((clampedValue - minValue) / span, 0), 1))
    }

    private var formattedValue: String {
        Self.formatScalar(clampedValue)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compactSpacing ? 2 : ThemeTokens.spacingSM) {
            HStack(alignment: .firstTextBaseline) {
                Text(label.uppercased())
                    .circuitTypography(.trackedCaption, weight: .medium)
                    .foregroundStyle(ThemeTokens.cream.opacity(0.92))
                    .lineLimit(1)

                Spacer(minLength: ThemeTokens.spacingSM)

                Text("\(formattedValue) \(unit.rawValue)")
                    .circuitTypography(.monospacedValue)
                    .foregroundStyle(ThemeTokens.cream)
                    .lineLimit(1)
            }

            GeometryReader { geometry in
                let thumbDiameter: CGFloat = 22
                let trackHeight: CGFloat = 4
                let usableWidth = max(1, geometry.size.width - thumbDiameter)
                let thumbOffsetX = normalizedFraction * usableWidth
                let activeWidth = thumbOffsetX + (thumbDiameter / 2)

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(ThemeTokens.inactiveComponent)
                        .frame(height: trackHeight)

                    Capsule(style: .continuous)
                        .fill(isEnabled ? ThemeTokens.signal : ThemeTokens.mutedBrass.opacity(0.4))
                        .frame(width: min(geometry.size.width, max(thumbDiameter / 2, activeWidth)), height: trackHeight)

                    Circle()
                        .fill(isEnabled ? ThemeTokens.cream : ThemeTokens.secondaryText)
                        .frame(width: thumbDiameter, height: thumbDiameter)
                        .shadow(color: Color.black.opacity(0.45), radius: 3, y: 1)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isDragging ? ThemeTokens.signal : Color.clear,
                                    lineWidth: 2
                                )
                        )
                        .offset(x: thumbOffsetX)
                }
                .frame(width: geometry.size.width, height: ThemeTokens.minimumTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            guard isEnabled else { return }
                            isDragging = true
                            let fraction = Double(
                                min(max((gesture.location.x - thumbDiameter / 2) / usableWidth, 0), 1)
                            )
                            let raw = minValue + fraction * (maxValue - minValue)
                            emitSnapped(raw)
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
            }
            .frame(height: ThemeTokens.minimumTouchTarget)
        }
        .opacity(isEnabled ? 1.0 : 0.65)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(formattedValue) \(unit.accessibilityName)")
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment:
                nudge(by: effectiveStep)
            case .decrement:
                nudge(by: -effectiveStep)
            @unknown default:
                break
            }
        }
        .accessibilityAction(named: Text("Decrease \(label)")) {
            guard isEnabled else { return }
            nudge(by: -effectiveStep)
        }
        .accessibilityAction(named: Text("Increase \(label)")) {
            guard isEnabled else { return }
            nudge(by: effectiveStep)
        }
    }

    private var effectiveStep: Double {
        step > 0 ? step : 1.0
    }

    private func nudge(by delta: Double) {
        emitSnapped(clampedValue + delta)
    }

    private func emitSnapped(_ rawValue: Double) {
        let stepSize = effectiveStep
        let steps = ((rawValue - minValue) / stepSize).rounded()
        var snapped = minValue + steps * stepSize
        snapped = min(max(snapped, minValue), maxValue)
        if abs(snapped - snapped.rounded()) < 1e-9 {
            snapped = snapped.rounded()
        }
        if abs(snapped - clampedValue) > 1e-9 {
            onChange(snapped)
        }
    }

    private static func formatScalar(_ value: Double) -> String {
        if abs(value - value.rounded()) < 1e-6 {
            return String(Int(value.rounded()))
        }
        var formatted = String(format: "%.2f", value)
        while formatted.contains(".") && formatted.hasSuffix("0") {
            formatted.removeLast()
        }
        if formatted.hasSuffix(".") {
            formatted.removeLast()
        }
        return formatted
    }
}
