import SwiftUI

/// Double-bordered brushed-brass sliding elevator doors with Reduce Motion cross-dissolve support.
public struct ElevatorDoorsView: View {
    private let doorProgress: CGFloat
    private let reduceMotion: Bool

    public init(doorProgress: CGFloat, reduceMotion: Bool = false) {
        self.doorProgress = min(max(doorProgress, 0), 1)
        self.reduceMotion = reduceMotion
    }

    public var body: some View {
        GeometryReader { geometry in
            let outerFrameInset: CGFloat = 6
            let innerWidth = max(0, geometry.size.width - outerFrameInset * 2)
            let innerHeight = max(0, geometry.size.height - outerFrameInset * 2)
            let seamWidth: CGFloat = 2
            let leafWidth = max(0, (innerWidth - seamWidth) / 2)
            let slideDistance = leafWidth * doorProgress

            ZStack {
                // Outer brass frame border
                Rectangle()
                    .fill(ThemeTokens.doorChannelBackground)
                    .overlay(
                        Rectangle()
                            .strokeBorder(ThemeTokens.brass.opacity(0.92), lineWidth: 2)
                    )

                // Inner architectural shaft and sliding door pair
                ZStack {
                    // Shaft interior revealed as doors part or dissolve
                    shaftInteriorView(progress: doorProgress)

                    // Symmetric brushed-brass doors with subtle metallic inner bevels at the seam
                    HStack(spacing: seamWidth) {
                        BrushedBrassPanelView(brushLineCount: 16)
                            .overlay(alignment: .trailing) {
                                Rectangle()
                                    .fill(ThemeTokens.cream.opacity(0.16))
                                    .frame(width: 1)
                            }
                            .overlay(alignment: .leading) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.28))
                                    .frame(width: 1)
                            }
                            .frame(width: leafWidth, height: innerHeight)
                            .offset(x: reduceMotion ? 0 : -slideDistance)

                        BrushedBrassPanelView(brushLineCount: 16)
                            .overlay(alignment: .leading) {
                                Rectangle()
                                    .fill(ThemeTokens.cream.opacity(0.12))
                                    .frame(width: 1)
                            }
                            .overlay(alignment: .trailing) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.28))
                                    .frame(width: 1)
                            }
                            .frame(width: leafWidth, height: innerHeight)
                            .offset(x: reduceMotion ? 0 : slideDistance)
                    }
                    .opacity(reduceMotion ? (1.0 - doorProgress) : 1.0)
                    .animation(
                        reduceMotion ? .easeInOut(duration: 0.16) : .easeInOut(duration: 0.36),
                        value: doorProgress
                    )
                }
                .frame(width: innerWidth, height: innerHeight)
                .clipped()
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.32), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 6)
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(ThemeTokens.cream.opacity(0.10))
                        .frame(height: 1)
                        .allowsHitTesting(false)
                }
                .overlay(
                    Rectangle()
                        .strokeBorder(ThemeTokens.mutedBrass.opacity(0.5), lineWidth: 1)
                )
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func shaftInteriorView(progress: CGFloat) -> some View {
        ZStack {
            ThemeTokens.gameplayBackground
            RadialGradient(
                colors: [
                    ThemeTokens.signal.opacity(0.16 * progress),
                    ThemeTokens.brass.opacity(0.06 * progress),
                    Color.clear
                ],
                center: .center,
                startRadius: 6,
                endRadius: 180
            )
            // Subtle architectural guide lines inside the shaft
            HStack {
                Rectangle()
                    .fill(ThemeTokens.mutedBrass.opacity(0.14))
                    .frame(width: 1)
                Spacer()
                Rectangle()
                    .fill(ThemeTokens.mutedBrass.opacity(0.14))
                    .frame(width: 1)
            }
            .padding(.horizontal, 18)
        }
    }
}
