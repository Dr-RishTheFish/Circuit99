import SwiftUI
import Circuit99Engine

/// Root brushed-brass elevator screen matching `01-elevator.png` with discreet Directory and Settings access.
public struct ElevatorView: View {
    private let currentFloorID: Int
    private let floorsDiscoveredCount: Int
    private let isWorkshopCompleted: Bool
    private let doorProgress: CGFloat
    private let isTransitioning: Bool
    private let reduceMotion: Bool
    private let statusNotice: String?
    private let onAscend: @MainActor () -> Void
    private let onOpenDirectory: @MainActor () -> Void
    private let onOpenSettings: @MainActor () -> Void

    public init(
        currentFloorID: Int,
        floorsDiscoveredCount: Int,
        isWorkshopCompleted: Bool,
        doorProgress: CGFloat,
        isTransitioning: Bool,
        reduceMotion: Bool,
        statusNotice: String?,
        onAscend: @escaping @MainActor () -> Void,
        onOpenDirectory: @escaping @MainActor () -> Void,
        onOpenSettings: @escaping @MainActor () -> Void
    ) {
        self.currentFloorID = currentFloorID
        self.floorsDiscoveredCount = floorsDiscoveredCount
        self.isWorkshopCompleted = isWorkshopCompleted
        self.doorProgress = doorProgress
        self.isTransitioning = isTransitioning
        self.reduceMotion = reduceMotion
        self.statusNotice = statusNotice
        self.onAscend = onAscend
        self.onOpenDirectory = onOpenDirectory
        self.onOpenSettings = onOpenSettings
    }

    private var indicatorSymbol: String {
        (isWorkshopCompleted && currentFloorID >= ProgressionState.prototypePlayableCap) ? "✓" : "↑"
    }

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .elevator)

            GeometryReader { geometry in
                let hasNotice = (statusNotice?.isEmpty == false)
                let doorCapRatio: CGFloat = hasNotice ? 0.34 : 0.42
                let doorMaxHeight = min(336, max(150, geometry.size.height * doorCapRatio))

                ViewThatFits(in: .vertical) {
                    compactFittingLayout(doorMaxHeight: doorMaxHeight)

                    ScrollView(showsIndicators: false) {
                        elevatorStackContent(compact: false, doorMaxHeight: min(260, doorMaxHeight))
                            .padding(.bottom, ThemeTokens.spacingLG)
                    }
                }
                .padding(.horizontal, ThemeTokens.outerPadding)
            }
        }
    }

    private func compactFittingLayout(doorMaxHeight: CGFloat) -> some View {
        elevatorStackContent(compact: true, doorMaxHeight: doorMaxHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func elevatorStackContent(compact: Bool, doorMaxHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.top, ThemeTokens.spacingXS)

            if compact {
                Spacer(minLength: ThemeTokens.spacingXS)
            } else {
                Spacer().frame(height: ThemeTokens.spacingMD)
            }

            VStack(spacing: 2) {
                Text("CIRCUIT")
                    .circuitTypography(.headerLabel, weight: .medium)
                    .foregroundStyle(ThemeTokens.cream.opacity(0.92))

                Text("99")
                    .circuitTypography(.heroNumeral)
                    .foregroundStyle(ThemeTokens.cream)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Circuit 99")

            FloorIndicatorView(floorID: currentFloorID, symbol: indicatorSymbol)
                .padding(.top, ThemeTokens.spacingXS)

            if compact {
                Spacer(minLength: ThemeTokens.spacingSM)
            } else {
                Spacer().frame(height: ThemeTokens.spacingMD)
            }

            ElevatorDoorsView(doorProgress: doorProgress, reduceMotion: reduceMotion)
                .aspectRatio(0.96, contentMode: .fit)
                .frame(maxWidth: 320, maxHeight: doorMaxHeight)
                .frame(minHeight: 150)

            if let statusNotice, !statusNotice.isEmpty {
                Text(statusNotice)
                    .circuitTypography(.subheadline)
                    .foregroundStyle(ThemeTokens.displayAmber)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, ThemeTokens.spacingSM)
                    .padding(.vertical, 6)
                    .brassCardSurface(
                        fillColor: ThemeTokens.diagnosticCardSurface,
                        borderColor: ThemeTokens.displayAmber.opacity(0.5),
                        cornerRadius: 8
                    )
                    .padding(.top, ThemeTokens.spacingSM)
                    .accessibilityIdentifier("elevator.statusNotice")
            }

            if compact {
                Spacer(minLength: ThemeTokens.spacingSM)
            } else {
                Spacer().frame(height: ThemeTokens.spacingLG)
            }

            Button(action: onAscend) {
                Text("ASCEND")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .disabled(isTransitioning)
            .accessibilityIdentifier("elevator.ascendButton")
            .accessibilityLabel("Ascend to Floor \(String(format: "%02d", currentFloorID))")

            Text("\(floorsDiscoveredCount) / \(ProgressionState.totalTowerFloors) FLOORS DISCOVERED")
                .circuitTypography(.trackedCaption, weight: .medium)
                .foregroundStyle(ThemeTokens.cream.opacity(0.74))
                .multilineTextAlignment(.center)
                .padding(.top, ThemeTokens.spacingSM)
                .padding(.bottom, ThemeTokens.spacingMD)
                .accessibilityIdentifier("elevator.progressLabel")
        }
    }

    private var headerBar: some View {
        HStack {
            Button(action: onOpenDirectory) {
                Image(systemName: "circle.grid.2x2")
            }
            .buttonStyle(MutedHeaderIconButtonStyle())
            .disabled(isTransitioning)
            .accessibilityIdentifier("elevator.directoryButton")
            .accessibilityLabel("Floor Directory")
            .accessibilityHint("Opens The Tower floor selection grid")

            Spacer()

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
            }
            .buttonStyle(MutedHeaderIconButtonStyle())
            .disabled(isTransitioning)
            .accessibilityIdentifier("elevator.settingsButton")
            .accessibilityLabel("Settings")
            .accessibilityHint("Opens sound, haptics, and progress settings")
        }
    }
}
