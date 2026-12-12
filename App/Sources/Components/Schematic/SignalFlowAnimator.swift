import SwiftUI
import Circuit99Engine

/// Pure math and drawing helpers for restrained scientific signal-flow animation along energized wires.
public enum SignalFlowAnimator: Sendable {
    /// Computes normalized dash phase from elapsed time and supplied power (faster at higher current, always calm).
    nonisolated public static func dashPhase(
        at date: Date,
        totalSuppliedPower: Double
    ) -> CGFloat {
        let clampedPower = max(0, min(abs(totalSuppliedPower), 200))
        // 20 pt/s at low power up to 54 pt/s at high power; visually clear without strobing
        let pointsPerSecond = 20.0 + sqrt(clampedPower) * 4.2
        let cycleLength = 24.0
        let offset = (date.timeIntervalSinceReferenceDate * pointsPerSecond)
            .truncatingRemainder(dividingBy: cycleLength)
        return -CGFloat(offset)
    }

    /// Draws soft animated current-flow pulses along active conducting wire paths.
    nonisolated public static func drawFlowPulses(
        in context: inout GraphicsContext,
        paths: [Path],
        phase: CGFloat
    ) {
        guard !paths.isEmpty else { return }
        let haloStyle = StrokeStyle(
            lineWidth: 4.5,
            lineCap: .round,
            lineJoin: .round,
            dash: [5, 19],
            dashPhase: phase
        )
        let coreStyle = StrokeStyle(
            lineWidth: 2.25,
            lineCap: .round,
            lineJoin: .round,
            dash: [5, 19],
            dashPhase: phase
        )

        for path in paths {
            context.stroke(
                path,
                with: .color(ThemeTokens.signal.opacity(0.28)),
                style: haloStyle
            )
            context.stroke(
                path,
                with: .color(ThemeTokens.cream.opacity(0.68)),
                style: coreStyle
            )
        }
    }
}

/// Timeline-driven pulse overlay strictly honoring `reduceMotion` and circuit activity.
public struct SignalFlowOverlayView: View {
    private let activeWirePaths: [Path]
    private let totalSuppliedPower: Double
    private let isEnabled: Bool
    private let reduceMotion: Bool

    public init(
        activeWirePaths: [Path],
        totalSuppliedPower: Double,
        isEnabled: Bool,
        reduceMotion: Bool
    ) {
        self.activeWirePaths = activeWirePaths
        self.totalSuppliedPower = totalSuppliedPower
        self.isEnabled = isEnabled
        self.reduceMotion = reduceMotion
    }

    private var shouldAnimate: Bool {
        isEnabled && !reduceMotion && !activeWirePaths.isEmpty
    }

    public var body: some View {
        if shouldAnimate {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
                Canvas { context, _ in
                    let phase = SignalFlowAnimator.dashPhase(
                        at: timeline.date,
                        totalSuppliedPower: totalSuppliedPower
                    )
                    SignalFlowAnimator.drawFlowPulses(
                        in: &context,
                        paths: activeWirePaths,
                        phase: phase
                    )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
