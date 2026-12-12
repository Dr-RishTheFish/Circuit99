import CoreHaptics
import UIKit

enum HapticEvent: Equatable, Sendable {
    case sliderDetent
    case slotSelect
    case keypadTap
    case submitDiagnostic
    case submitSuccess
    case elevatorMotion
}

@MainActor
final class HapticService {
    private(set) var isEnabled: Bool
    let supportsCoreHaptics: Bool

    private var hapticEngine: CHHapticEngine?
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let lightImpactGenerator = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpactGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let notificationGenerator = UINotificationFeedbackGenerator()

    init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
        self.supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled {
            hapticEngine?.stop(completionHandler: nil)
            hapticEngine = nil
        }
    }

    func prepare(for event: HapticEvent) {
        guard isEnabled else { return }
        switch event {
        case .sliderDetent, .slotSelect:
            selectionGenerator.prepare()
        case .keypadTap, .elevatorMotion:
            lightImpactGenerator.prepare()
        case .submitDiagnostic, .submitSuccess:
            notificationGenerator.prepare()
            mediumImpactGenerator.prepare()
        }
    }

    func play(_ event: HapticEvent) {
        guard isEnabled else { return }

        if supportsCoreHaptics, playCoreHapticIfAvailable(for: event) {
            return
        }

        switch event {
        case .sliderDetent, .slotSelect:
            selectionGenerator.selectionChanged()
        case .keypadTap:
            lightImpactGenerator.impactOccurred(intensity: 0.6)
        case .elevatorMotion:
            lightImpactGenerator.impactOccurred(intensity: 0.45)
        case .submitDiagnostic:
            notificationGenerator.notificationOccurred(.warning)
        case .submitSuccess:
            notificationGenerator.notificationOccurred(.success)
        }
    }

    private func playCoreHapticIfAvailable(for event: HapticEvent) -> Bool {
        guard supportsCoreHaptics else { return false }

        do {
            let engine = try ensureStartedEngine()
            let (intensity, sharpness, duration): (Float, Float, TimeInterval) = switch event {
            case .sliderDetent:
                (0.45, 0.75, 0.04)
            case .slotSelect:
                (0.55, 0.65, 0.05)
            case .keypadTap:
                (0.4, 0.7, 0.03)
            case .elevatorMotion:
                (0.35, 0.25, 0.14)
            case .submitDiagnostic:
                (0.6, 0.35, 0.12)
            case .submitSuccess:
                (0.85, 0.6, 0.12)
            }

            let intensityParam = CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity)
            let sharpnessParam = CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            let hapticEvent = CHHapticEvent(
                eventType: duration > 0.08 ? .hapticContinuous : .hapticTransient,
                parameters: [intensityParam, sharpnessParam],
                relativeTime: 0,
                duration: duration
            )
            let pattern = try CHHapticPattern(events: [hapticEvent], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            // Fall back safely to UIKit feedback generators; never crash or propagate haptic errors.
            return false
        }
    }

    private func ensureStartedEngine() throws -> CHHapticEngine {
        if let existing = hapticEngine {
            try existing.start()
            return existing
        }

        let created = try CHHapticEngine()
        created.isAutoShutdownEnabled = true
        created.stoppedHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.hapticEngine = nil
            }
        }
        created.resetHandler = { [weak self] in
            Task { @MainActor [weak self] in
                try? self?.hapticEngine?.start()
            }
        }
        try created.start()
        self.hapticEngine = created
        return created
    }
}
