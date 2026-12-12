import Foundation

/// Pure parser and keypad buffer helper for numeric instrument input.
public enum NumericalInputParser {
    public static let maxDigitCount = 10
    public static let maxMagnitude = 1e9

    public static func parse(_ raw: String) -> ParsedNumericalInput {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .empty
        }

        if trimmed == "-" || trimmed == "+" || trimmed == "." || trimmed == "-." || trimmed == "+." {
            return .incomplete(trimmed)
        }

        var dotCount = 0
        var digitCount = 0

        for (offset, char) in trimmed.enumerated() {
            if char == "-" || char == "+" {
                if offset != 0 {
                    return .invalid("Place the sign only at the start of the number.")
                }
            } else if char == "." {
                dotCount += 1
                if dotCount > 1 {
                    return .invalid("Use at most one decimal point.")
                }
            } else if char.isASCII && char.isNumber {
                digitCount += 1
            } else {
                return .invalid("Enter digits, an optional leading minus sign, and at most one decimal point.")
            }
        }

        if digitCount == 0 {
            return .incomplete(trimmed)
        }

        if trimmed.hasSuffix(".") {
            return .incomplete(trimmed)
        }

        if digitCount > maxDigitCount {
            return .invalid("Value exceeds maximum instrument digit capacity (\(maxDigitCount) digits).")
        }

        guard let value = Double(trimmed), value.isFinite else {
            return .invalid("Value could not be represented as a finite number.")
        }

        if abs(value) > maxMagnitude {
            return .invalid("Value exceeds instrument range.")
        }

        let normalized = value == 0.0 ? 0.0 : value
        return .valid(normalized)
    }

    public static func appendingDigit(_ digit: Character, to input: String) -> String {
        guard digit.isASCII && digit.isNumber else { return input }
        let currentDigits = input.filter { $0.isASCII && $0.isNumber }.count
        guard currentDigits < maxDigitCount else { return input }

        if input == "0" {
            return String(digit)
        }
        if input == "-0" {
            return "-\(digit)"
        }
        return input + String(digit)
    }

    public static func appendingDecimalPoint(to input: String) -> String {
        guard !input.contains(".") else { return input }
        if input.isEmpty {
            return "0."
        }
        if input == "-" {
            return "-0."
        }
        if input == "+" {
            return "0."
        }
        return input + "."
    }

    public static func togglingSign(of input: String) -> String {
        if input.hasPrefix("-") {
            return String(input.dropFirst())
        }
        if input.hasPrefix("+") {
            return "-" + String(input.dropFirst())
        }
        return "-" + input
    }

    public static func deletingLastCharacter(from input: String) -> String {
        guard !input.isEmpty else { return "" }
        return String(input.dropLast())
    }
}
