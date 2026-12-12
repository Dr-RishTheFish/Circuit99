import SwiftUI

/// Typographic roles for Circuit 99, built strictly on system fonts with Dynamic Type support.
public enum TypographyRole: Sendable {
    /// Large serif tower numeral (`99`).
    case heroNumeral
    /// Serif display headings (`The Tower`, `Cleared.`, `Workshop Complete.`).
    case displayTitle
    /// Serif italic/display equations inside cards (`V = IR`).
    case formulaDisplay
    /// Tracked uppercase screen titles (`OHM'S LAW`).
    case screenTitle
    /// Tracked uppercase micro-headers (`CIRCUIT`, `FLOOR 01`, `FLOOR DIRECTORY`).
    case headerLabel
    /// Tracked uppercase primary CTA text (`ASCEND`, `RESTORE POWER`, `NEXT FLOOR ↑`).
    case buttonLabel
    /// Tracked uppercase secondary action labels (`REPLAY FLOOR`, `RETURN TO ELEVATOR`).
    case secondaryActionLabel
    /// Tracked uppercase captions (`0 / 99 FLOORS DISCOVERED`, `THE UNKNOWN AWAITS`, concept badges).
    case trackedCaption
    /// Body instructional copy, hints, diagnostics, and explanations.
    case body
    /// Supporting secondary copy and captions.
    case subheadline
    /// Large monospaced amber floor indicator (`01 ↑`).
    case monospacedIndicator
    /// Large monospaced live measurement pill (`I = 3.00 A`).
    case monospacedReadout
    /// Monospaced elapsed timer (`00:24`).
    case monospacedTimer
    /// Monospaced control values (`4 Ω`) and formula substitutions.
    case monospacedValue
    /// Monospaced circular directory floor numbers (`01`–`99`).
    case directoryNumber

    var baseSize: CGFloat {
        switch self {
        case .heroNumeral: 64
        case .displayTitle: 38
        case .formulaDisplay: 30
        case .screenTitle: 26
        case .headerLabel: 13
        case .buttonLabel: 15
        case .secondaryActionLabel: 13
        case .trackedCaption: 11.5
        case .body: 15
        case .subheadline: 13.5
        case .monospacedIndicator: 27
        case .monospacedReadout: 23
        case .monospacedTimer: 15
        case .monospacedValue: 16
        case .directoryNumber: 16
        }
    }

    var maximumScaledSize: CGFloat? {
        switch self {
        case .heroNumeral: 80
        case .displayTitle: 48
        case .formulaDisplay: 40
        case .monospacedIndicator: 34
        case .directoryNumber: 22
        default: nil
        }
    }

    var weight: Font.Weight {
        switch self {
        case .heroNumeral, .displayTitle, .formulaDisplay:
            .regular
        case .screenTitle, .buttonLabel:
            .semibold
        case .headerLabel, .secondaryActionLabel, .trackedCaption, .monospacedIndicator, .monospacedReadout, .monospacedValue, .directoryNumber:
            .medium
        case .body, .subheadline, .monospacedTimer:
            .regular
        }
    }

    var design: Font.Design {
        switch self {
        case .heroNumeral, .displayTitle, .formulaDisplay:
            .serif
        case .monospacedIndicator, .monospacedReadout, .monospacedTimer, .monospacedValue, .directoryNumber:
            .monospaced
        case .screenTitle, .headerLabel, .buttonLabel, .secondaryActionLabel, .trackedCaption, .body, .subheadline:
            .default
        }
    }

    var textStyle: Font.TextStyle {
        switch self {
        case .heroNumeral: .largeTitle
        case .displayTitle, .formulaDisplay: .title
        case .screenTitle, .monospacedIndicator, .monospacedReadout: .title2
        case .buttonLabel, .body, .monospacedValue, .directoryNumber: .body
        case .headerLabel, .secondaryActionLabel, .subheadline, .monospacedTimer: .subheadline
        case .trackedCaption: .caption
        }
    }

    var tracking: CGFloat {
        switch self {
        case .headerLabel: 4.0
        case .screenTitle: 3.2
        case .buttonLabel: 2.6
        case .secondaryActionLabel: 2.4
        case .trackedCaption: 2.0
        case .monospacedIndicator: 2.0
        default: 0
        }
    }

    var usesMonospacedDigits: Bool {
        switch self {
        case .monospacedIndicator, .monospacedReadout, .monospacedTimer, .monospacedValue, .directoryNumber, .trackedCaption:
            true
        default:
            false
        }
    }

    var isItalic: Bool {
        self == .formulaDisplay
    }
}

/// Applies Dynamic Type scaling alongside exact system font design, weight, tracking, and monospaced digits.
public struct CircuitTypographyModifier: ViewModifier {
    private let role: TypographyRole
    private let customWeight: Font.Weight?
    @ScaledMetric private var scaledSize: CGFloat

    public init(role: TypographyRole, weight: Font.Weight? = nil) {
        self.role = role
        self.customWeight = weight
        self._scaledSize = ScaledMetric(wrappedValue: role.baseSize, relativeTo: role.textStyle)
    }

    public func body(content: Content) -> some View {
        let clampedSize: CGFloat = {
            if let maxCap = role.maximumScaledSize {
                return min(scaledSize, maxCap)
            }
            return scaledSize
        }()

        let baseFont = Font.system(
            size: clampedSize,
            weight: customWeight ?? role.weight,
            design: role.design
        )
        let styledFont: Font = {
            var font = baseFont
            if role.isItalic {
                font = font.italic()
            }
            if role.usesMonospacedDigits {
                font = font.monospacedDigit()
            }
            return font
        }()

        return content
            .font(styledFont)
            .tracking(role.tracking)
    }
}

extension View {
    /// Applies a Circuit 99 typographic role supporting Dynamic Type and consistent tracking.
    public func circuitTypography(_ role: TypographyRole, weight: Font.Weight? = nil) -> some View {
        modifier(CircuitTypographyModifier(role: role, weight: weight))
    }
}
