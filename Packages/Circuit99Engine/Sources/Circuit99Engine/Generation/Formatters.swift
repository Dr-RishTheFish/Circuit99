import Foundation

/// Deterministic engineering number and timer formatters using POSIX decimal punctuation.
public enum EngineeringFormatter {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    /// Formats a number with fixed decimal precision (e.g., `3.0` with precision `2` -> `"3.00"`),
    /// normalizing `-0.0` to positive zero formatting.
    public static func fixed(_ value: Double, precision: Int = 2) -> String {
        guard value.isFinite else { return "--" }
        let clampedPrecision = max(0, min(6, precision))
        let scale = pow(10.0, Double(clampedPrecision))
        let rounded = (value * scale).rounded() / scale
        let normalized = rounded == 0.0 ? 0.0 : rounded
        return String(format: "%.\(clampedPrecision)f", locale: posixLocale, normalized)
    }

    /// Formats exact or near-integers without trailing decimals (e.g., `4.0` -> `"4"`),
    /// otherwise trims trailing zeros up to `maxPrecision` (e.g., `2.5` -> `"2.5"`).
    public static func compact(_ value: Double, maxPrecision: Int = 2) -> String {
        guard value.isFinite else { return "--" }
        let clampedPrecision = max(0, min(6, maxPrecision))
        let scale = pow(10.0, Double(clampedPrecision))
        let rounded = (value * scale).rounded() / scale
        let normalized = rounded == 0.0 ? 0.0 : rounded

        if abs(normalized - normalized.rounded()) < 1e-9 {
            return String(format: "%.0f", locale: posixLocale, normalized.rounded() == 0.0 ? 0.0 : normalized.rounded())
        }

        var text = String(format: "%.\(clampedPrecision)f", locale: posixLocale, normalized)
        if text.contains(".") {
            while text.last == "0" {
                text.removeLast()
            }
            if text.last == "." {
                text.removeLast()
            }
        }
        return text
    }

    /// Formats a measurement with fixed precision and unit (e.g., `"3.00 A"`).
    public static func measurement(_ value: Double, unit: EngineeringUnit, precision: Int = 2) -> String {
        "\(fixed(value, precision: precision)) \(unit.rawValue)"
    }

    /// Formats a measurement compactly with unit (e.g., `"4 Ω"` or `"1.5 A"`).
    public static func compactMeasurement(_ value: Double, unit: EngineeringUnit, maxPrecision: Int = 2) -> String {
        "\(compact(value, maxPrecision: maxPrecision)) \(unit.rawValue)"
    }

    /// Formats elapsed seconds as `MM:SS` (e.g., `24 -> "00:24"`).
    public static func elapsedTimer(_ seconds: Double) -> String {
        let totalSeconds = seconds.isFinite ? max(0, Int(seconds.rounded(.down))) : 0
        let minutes = totalSeconds / 60
        let remainingSeconds = totalSeconds % 60
        return String(format: "%02d:%02d", locale: posixLocale, minutes, remainingSeconds)
    }
}
