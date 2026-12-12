import SwiftUI
import Circuit99Engine

/// Restrained dark brass Settings modal with sound, haptics, timer, reduce motion, and confirmed reset.
public struct SettingsSheetView: View {
    private let settings: PlayerSettingsDTO
    private let onUpdate: @MainActor (PlayerSettingsDTO) -> Void
    private let onResetProgress: @MainActor () -> Void
    private let onClose: @MainActor () -> Void

    @State private var isShowingResetAlert = false

    public init(
        settings: PlayerSettingsDTO,
        onUpdate: @escaping @MainActor (PlayerSettingsDTO) -> Void,
        onResetProgress: @escaping @MainActor () -> Void,
        onClose: @escaping @MainActor () -> Void
    ) {
        self.settings = settings
        self.onUpdate = onUpdate
        self.onResetProgress = onResetProgress
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .elevator)

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.top, ThemeTokens.spacingMD)
                    .padding(.bottom, ThemeTokens.spacingLG)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: ThemeTokens.spacingLG) {
                        preferencesCard
                        resetProgressSection
                        versionFooter
                    }
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.bottom, ThemeTokens.spacingXL)
                }
            }
        }
        .alert("Reset Local Progress?", isPresented: $isShowingResetAlert) {
            Button("Reset Progress", role: .destructive) {
                onResetProgress()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently clears all floor stars, attempt logs, and any in-progress challenge on this device.")
        }
    }

    private var headerBar: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 4) {
                Text("PREFERENCES")
                    .circuitTypography(.headerLabel, weight: .medium)
                    .foregroundStyle(ThemeTokens.mutedBrass)

                Text("Settings")
                    .circuitTypography(.displayTitle)
                    .foregroundStyle(ThemeTokens.cream)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, ThemeTokens.spacingXS)

            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(MutedHeaderIconButtonStyle(tintColor: ThemeTokens.mutedBrass))
            .accessibilityIdentifier("settings.closeButton")
            .accessibilityLabel("Close Settings")
        }
    }

    private var preferencesCard: some View {
        VStack(spacing: 0) {
            settingToggleRow(
                title: "Sound Effects",
                subtitle: "Subtle synthesized relay clicks and circuit tones.",
                isOn: binding(for: \.soundEnabled),
                identifier: "settings.soundToggle"
            )

            rowDivider

            settingToggleRow(
                title: "Haptics",
                subtitle: "Tactile detents for dials, switches, and elevator doors.",
                isOn: binding(for: \.hapticsEnabled),
                identifier: "settings.hapticsToggle"
            )

            rowDivider

            settingToggleRow(
                title: "Show Elapsed Timer",
                subtitle: "Optional active floor clock; never affects star ratings.",
                isOn: binding(for: \.showTimer),
                identifier: "settings.timerToggle"
            )

            rowDivider

            settingToggleRow(
                title: "Reduced Motion",
                subtitle: "Cross-dissolves doors and disables animated current pulses. Always honors system Reduce Motion.",
                isOn: binding(for: \.reduceMotionOverride),
                identifier: "settings.reduceMotionToggle"
            )
        }
        .brassCardSurface(
            fillColor: ThemeTokens.warmCardSurface,
            borderColor: ThemeTokens.mutedBrass.opacity(0.35)
        )
    }

    private var resetProgressSection: some View {
        VStack(alignment: .leading, spacing: ThemeTokens.spacingXS) {
            Button {
                isShowingResetAlert = true
            } label: {
                HStack(spacing: ThemeTokens.spacingSM) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .medium))
                    Text("RESET LOCAL PROGRESS")
                        .circuitTypography(.secondaryActionLabel, weight: .semibold)
                    Spacer()
                }
                .foregroundStyle(ThemeTokens.displayAmber)
                .padding(.horizontal, ThemeTokens.spacingMD)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .brassCardSurface(
                fillColor: ThemeTokens.diagnosticCardSurface,
                borderColor: ThemeTokens.displayAmber.opacity(0.48)
            )
            .accessibilityIdentifier("settings.resetProgressButton")
            .accessibilityLabel("Reset Local Progress")

            Text("Clears completed floors, star ratings, and active snapshots stored locally.")
                .circuitTypography(.subheadline)
                .foregroundStyle(ThemeTokens.secondaryText)
                .padding(.horizontal, 4)
        }
    }

    private var versionFooter: some View {
        HStack {
            Text("APP VERSION")
                .circuitTypography(.trackedCaption, weight: .medium)
                .foregroundStyle(ThemeTokens.secondaryText)

            Spacer()

            Text("0.1")
                .circuitTypography(.monospacedValue)
                .foregroundStyle(ThemeTokens.cream.opacity(0.85))
                .accessibilityIdentifier("settings.versionLabel")
        }
        .padding(.horizontal, ThemeTokens.spacingMD)
        .padding(.vertical, ThemeTokens.spacingSM)
        .brassCardSurface(
            fillColor: ThemeTokens.warmCardSurface.opacity(0.65),
            borderColor: ThemeTokens.mutedBrass.opacity(0.24)
        )
    }

    private var rowDivider: some View {
        Divider()
            .overlay(ThemeTokens.mutedBrass.opacity(0.22))
            .padding(.horizontal, ThemeTokens.spacingMD)
    }

    @ViewBuilder
    private func settingToggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        identifier: String
    ) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .circuitTypography(.body, weight: .medium)
                    .foregroundStyle(ThemeTokens.cream)

                Text(subtitle)
                    .circuitTypography(.subheadline)
                    .foregroundStyle(ThemeTokens.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
        }
        .tint(ThemeTokens.brass)
        .padding(.horizontal, ThemeTokens.spacingMD)
        .padding(.vertical, ThemeTokens.spacingSM)
        .frame(minHeight: ThemeTokens.minimumTouchTarget)
        .accessibilityIdentifier(identifier)
    }

    private func binding(for keyPath: WritableKeyPath<PlayerSettingsDTO, Bool>) -> Binding<Bool> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { newValue in
                var updated = settings
                updated[keyPath: keyPath] = newValue
                onUpdate(updated)
            }
        )
    }
}
