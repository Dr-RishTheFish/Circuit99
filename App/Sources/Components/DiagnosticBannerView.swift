import SwiftUI
import Circuit99Engine

/// Restrained amber hairline diagnostic banner providing physical/math context without punitive phrasing.
public struct DiagnosticBannerView: View {
    private let message: String
    private let severity: DiagnosticSeverity

    public init(feedback: DiagnosticFeedback) {
        self.message = feedback.message
        self.severity = feedback.severity
    }

    public init(message: String, severity: DiagnosticSeverity = .warning) {
        self.message = message
        self.severity = severity
    }

    private var iconName: String {
        switch severity {
        case .warning: "exclamationmark.triangle"
        case .formatPrompt: "info.circle"
        }
    }

    public var body: some View {
        HStack(alignment: .top, spacing: ThemeTokens.spacingSM) {
            Image(systemName: iconName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ThemeTokens.displayAmber)
                .padding(.top, 2)

            Text(message)
                .circuitTypography(.body)
                .foregroundStyle(ThemeTokens.cream)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ThemeTokens.spacingMD)
        .padding(.vertical, ThemeTokens.spacingSM)
        .brassCardSurface(
            fillColor: ThemeTokens.diagnosticCardSurface,
            borderColor: ThemeTokens.displayAmber.opacity(0.72),
            borderWidth: 1,
            cornerRadius: ThemeTokens.cornerRadius
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Diagnostic: \(message)")
        .accessibilityIdentifier("challenge.diagnosticBanner")
    }
}
