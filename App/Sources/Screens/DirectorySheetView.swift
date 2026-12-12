import SwiftUI
import Circuit99Engine

/// Scrollable 4-column Tower Directory covering Floors 01–99 with non-color state distinction.
public struct DirectorySheetView: View {
    private let progression: ProgressionState
    private let descriptors: [FloorDescriptor]
    private let inlineNotice: String?
    private let onSelectFloor: @MainActor (Int) -> Void
    private let onClose: @MainActor () -> Void

    public init(
        progression: ProgressionState,
        descriptors: [FloorDescriptor],
        inlineNotice: String?,
        onSelectFloor: @escaping @MainActor (Int) -> Void,
        onClose: @escaping @MainActor () -> Void
    ) {
        self.progression = progression
        self.descriptors = descriptors
        self.inlineNotice = inlineNotice
        self.onSelectFloor = onSelectFloor
        self.onClose = onClose
    }

    private var descriptorLookup: [Int: FloorDescriptor] {
        Dictionary(uniqueKeysWithValues: descriptors.map { ($0.floorID, $0) })
    }

    private var playableFloorIDs: [Int] {
        Array(1...ProgressionState.prototypePlayableCap)
    }

    private var futureFloorIDs: [Int] {
        Array((ProgressionState.prototypePlayableCap + 1)...ProgressionState.totalTowerFloors)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    public var body: some View {
        ZStack {
            CircuitBackdropView(kind: .directory)

            VStack(spacing: 0) {
                headerSection
                    .padding(.horizontal, ThemeTokens.outerPadding)
                    .padding(.top, ThemeTokens.spacingMD)
                    .padding(.bottom, ThemeTokens.spacingSM)

                if let inlineNotice, !inlineNotice.isEmpty {
                    DiagnosticBannerView(message: inlineNotice, severity: .formatPrompt)
                        .padding(.horizontal, ThemeTokens.outerPadding)
                        .padding(.bottom, ThemeTokens.spacingSM)
                        .accessibilityIdentifier("directory.inlineNotice")
                }

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: true) {
                        VStack(spacing: ThemeTokens.spacingLG) {
                            LazyVGrid(columns: columns, spacing: ThemeTokens.spacingMD) {
                                ForEach(playableFloorIDs, id: \.self) { floorID in
                                    floorCell(for: floorID)
                                        .id(floorID)
                                }
                            }

                            VStack(spacing: ThemeTokens.spacingSM) {
                                Rectangle()
                                    .fill(ThemeTokens.mutedBrass.opacity(0.45))
                                    .frame(height: 1)

                                Text("THE UNKNOWN AWAITS · FLOORS 11–99")
                                    .circuitTypography(.trackedCaption, weight: .medium)
                                    .foregroundStyle(ThemeTokens.mutedBrass)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.top, ThemeTokens.spacingXS)

                            LazyVGrid(columns: columns, spacing: ThemeTokens.spacingMD) {
                                ForEach(futureFloorIDs, id: \.self) { floorID in
                                    floorCell(for: floorID)
                                        .id(floorID)
                                }
                            }
                        }
                        .padding(.horizontal, ThemeTokens.outerPadding)
                        .padding(.top, ThemeTokens.spacingXS)
                        .padding(.bottom, ThemeTokens.spacingXL)
                    }
                    .onAppear {
                        let target = progression.currentTargetFloorID
                        if target > 8 {
                            proxy.scrollTo(target, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var headerSection: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 4) {
                Text("FLOOR DIRECTORY")
                    .circuitTypography(.headerLabel, weight: .medium)
                    .foregroundStyle(ThemeTokens.mutedBrass)

                Text("The Tower")
                    .circuitTypography(.displayTitle)
                    .foregroundStyle(ThemeTokens.cream)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, ThemeTokens.spacingXS)

            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(MutedHeaderIconButtonStyle(tintColor: ThemeTokens.mutedBrass))
            .accessibilityIdentifier("directory.closeButton")
            .accessibilityLabel("Close Floor Directory")
        }
    }

    @ViewBuilder
    private func floorCell(for floorID: Int) -> some View {
        let status = progression.status(for: floorID)
        let descriptor = descriptorLookup[floorID]
        let padded = String(format: "%02d", floorID)

        Button {
            onSelectFloor(floorID)
        } label: {
            ZStack {
                Circle()
                    .fill(circleFill(for: status))
                    .overlay(
                        Circle()
                            .strokeBorder(circleBorder(for: status), lineWidth: borderWidth(for: status))
                    )

                Text(padded)
                    .circuitTypography(.directoryNumber, weight: status == .current ? .bold : .medium)
                    .foregroundStyle(numberColor(for: status))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                bottomIndicator(for: status)
            }
            .frame(width: 58, height: 58)
            .frame(minWidth: ThemeTokens.minimumTouchTarget, minHeight: ThemeTokens.minimumTouchTarget)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("directory.floor.\(padded)")
        .accessibilityLabel(accessibilityLabel(for: padded, status: status, descriptor: descriptor))
        .accessibilityHint(accessibilityHint(for: status))
        .accessibilityAddTraits(status == .current ? .isSelected : [])
    }

    @ViewBuilder
    private func bottomIndicator(for status: FloorStatus) -> some View {
        switch status {
        case .completed(let bestStars):
            HStack(spacing: 3) {
                ForEach(1...3, id: \.self) { starIndex in
                    Circle()
                        .fill(starIndex <= bestStars ? ThemeTokens.brass : ThemeTokens.inactiveComponent)
                        .frame(width: 4.5, height: 4.5)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Capsule().fill(ThemeTokens.directoryBackground))
            .offset(y: 28)

        case .locked:
            Image(systemName: "lock.fill")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(ThemeTokens.secondaryText.opacity(0.85))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Circle().fill(ThemeTokens.directoryBackground))
                .offset(y: 28)

        case .current, .futureUnavailable:
            EmptyView()
        }
    }

    private func circleFill(for status: FloorStatus) -> Color {
        switch status {
        case .current: ThemeTokens.brass
        case .completed: ThemeTokens.warmCardSurface
        case .locked: Color(hex: 0x151612)
        case .futureUnavailable: ThemeTokens.directoryBackground
        }
    }

    private func circleBorder(for status: FloorStatus) -> Color {
        switch status {
        case .current: ThemeTokens.brass
        case .completed: ThemeTokens.mutedBrass.opacity(0.88)
        case .locked: ThemeTokens.mutedBrass.opacity(0.32)
        case .futureUnavailable: ThemeTokens.inactiveComponent
        }
    }

    private func borderWidth(for status: FloorStatus) -> CGFloat {
        switch status {
        case .current: 0
        case .completed: 1.5
        case .locked, .futureUnavailable: 1.0
        }
    }

    private func numberColor(for status: FloorStatus) -> Color {
        switch status {
        case .current: ThemeTokens.obsidianInk
        case .completed: ThemeTokens.cream
        case .locked: ThemeTokens.secondaryText.opacity(0.82)
        case .futureUnavailable: ThemeTokens.secondaryText.opacity(0.45)
        }
    }

    private func accessibilityLabel(
        for paddedFloor: String,
        status: FloorStatus,
        descriptor: FloorDescriptor?
    ) -> String {
        let topic = descriptor?.topic ?? "Future Expansion"
        switch status {
        case .completed(let bestStars):
            return "Floor \(paddedFloor), \(topic), Completed, \(bestStars) of 3 stars"
        case .current:
            return "Floor \(paddedFloor), \(topic), Current floor"
        case .locked:
            return "Floor \(paddedFloor), \(topic), Locked"
        case .futureUnavailable:
            return "Floor \(paddedFloor), Future sector, Unavailable"
        }
    }

    private func accessibilityHint(for status: FloorStatus) -> String {
        switch status {
        case .completed: "Double tap to replay floor"
        case .current: "Double tap to enter floor"
        case .locked: "Complete previous floors to unlock"
        case .futureUnavailable: "Floors 11 through 99 await future updates"
        }
    }
}
