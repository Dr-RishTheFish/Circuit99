import SwiftUI

/// Architectural screen backdrops matching the approved Circuit 99 palette.
public enum CircuitBackdropKind: Sendable {
    case elevator
    case gameplay
    case directory

    var baseColor: Color {
        switch self {
        case .elevator: ThemeTokens.elevatorBackground
        case .gameplay: ThemeTokens.gameplayBackground
        case .directory: ThemeTokens.directoryBackground
        }
    }

    var ambientTopHighlight: Color {
        switch self {
        case .elevator: Color(hex: 0x262317).opacity(0.65)
        case .gameplay: Color(hex: 0x131C2B).opacity(0.55)
        case .directory: Color(hex: 0x1B1A14).opacity(0.45)
        }
    }
}

/// Full-bleed atmospheric dark backdrop with a subtle top-center radial vignette.
public struct CircuitBackdropView: View {
    private let kind: CircuitBackdropKind

    public init(kind: CircuitBackdropKind) {
        self.kind = kind
    }

    public var body: some View {
        ZStack {
            kind.baseColor
            RadialGradient(
                colors: [
                    kind.ambientTopHighlight,
                    kind.baseColor.opacity(0.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.16),
                startRadius: 10,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

/// Dark instrument card container with subtle hairline brass framing.
public struct BrassCardSurfaceModifier: ViewModifier {
    private let fillColor: Color
    private let borderColor: Color
    private let borderWidth: CGFloat
    private let cornerRadius: CGFloat

    public init(
        fillColor: Color = ThemeTokens.warmCardSurface,
        borderColor: Color = ThemeTokens.mutedBrass.opacity(0.38),
        borderWidth: CGFloat = 1,
        cornerRadius: CGFloat = ThemeTokens.cornerRadius
    ) {
        self.fillColor = fillColor
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: borderWidth)
            )
    }
}

/// Subtle brushed-brass vertical metallic finish strictly for architectural door panels.
public struct BrushedBrassPanelView: View {
    private let brushLineCount: Int

    public init(brushLineCount: Int = 18) {
        self.brushLineCount = brushLineCount
    }

    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: ThemeTokens.brassShadow, location: 0.00),
                        .init(color: ThemeTokens.brassMid.opacity(0.88), location: 0.20),
                        .init(color: ThemeTokens.brass.opacity(0.95), location: 0.44),
                        .init(color: ThemeTokens.brassHighlight.opacity(0.82), location: 0.52),
                        .init(color: ThemeTokens.brassMid.opacity(0.86), location: 0.78),
                        .init(color: ThemeTokens.brassShadow, location: 1.00)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                // Subtle vertical architectural sheen modulation
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.14),
                        Color.white.opacity(0.06),
                        Color.black.opacity(0.22)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Fine vertical brushed-metal grain strictly clipped to the door panel
                Canvas { context, size in
                    guard brushLineCount > 0, size.width > 0, size.height > 0 else { return }
                    let spacing = size.width / CGFloat(brushLineCount + 1)
                    for index in 1...brushLineCount {
                        let x = spacing * CGFloat(index)
                        var path = Path()
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                        let isBright = index.isMultiple(of: 3)
                        let color = isBright
                            ? Color.white.opacity(0.045)
                            : Color.black.opacity(0.065)
                        context.stroke(path, with: .color(color), lineWidth: 0.75)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .overlay(
                Rectangle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                ThemeTokens.cream.opacity(0.22),
                                ThemeTokens.brassShadow.opacity(0.75)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .clipped()
        }
    }
}

extension View {
    /// Applies a Circuit 99 hairline-bordered card surface.
    public func brassCardSurface(
        fillColor: Color = ThemeTokens.warmCardSurface,
        borderColor: Color = ThemeTokens.mutedBrass.opacity(0.38),
        borderWidth: CGFloat = 1,
        cornerRadius: CGFloat = ThemeTokens.cornerRadius
    ) -> some View {
        modifier(
            BrassCardSurfaceModifier(
                fillColor: fillColor,
                borderColor: borderColor,
                borderWidth: borderWidth,
                cornerRadius: cornerRadius
            )
        )
    }
}
