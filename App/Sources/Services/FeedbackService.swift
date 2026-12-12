import Foundation
import Observation
import Circuit99Engine

enum FeedbackEvent: Equatable, Sendable {
    case elevatorAscend
    case elevatorReturn
    case sliderStep
    case slotSelect
    case partAssign
    case keypadKey
    case hintReveal
    case diagnosticWarning
    case challengeCleared
    case workshopCompleted
}

@MainActor
protocol FeedbackAudioHandling: AnyObject {
    func play(event: FeedbackEvent)
}

@MainActor
@Observable
final class FeedbackService {
    let haptics: HapticService
    private(set) var settings: PlayerSettingsDTO
    var audioHandler: (any FeedbackAudioHandling)?

    init(
        settings: PlayerSettingsDTO = PlayerSettingsDTO(),
        haptics: HapticService? = nil,
        audioHandler: (any FeedbackAudioHandling)? = nil
    ) {
        self.settings = settings
        self.haptics = haptics ?? HapticService(isEnabled: settings.hapticsEnabled)
        self.audioHandler = audioHandler
    }

    func updateSettings(_ newSettings: PlayerSettingsDTO) {
        settings = newSettings
        haptics.setEnabled(newSettings.hapticsEnabled)
    }

    func shouldReduceMotion(environmentReduceMotion: Bool? = nil) -> Bool {
        MotionPreference.shouldReduceMotion(
            settings: settings,
            environmentReduceMotion: environmentReduceMotion
        )
    }

    func trigger(_ event: FeedbackEvent) {
        if settings.hapticsEnabled, let hapticEvent = Self.mapToHapticEvent(event) {
            haptics.play(hapticEvent)
        }
        if settings.soundEnabled {
            audioHandler?.play(event: event)
        }
    }

    private static func mapToHapticEvent(_ event: FeedbackEvent) -> HapticEvent? {
        switch event {
        case .elevatorAscend, .elevatorReturn:
            return .elevatorMotion
        case .sliderStep:
            return .sliderDetent
        case .slotSelect, .partAssign, .hintReveal:
            return .slotSelect
        case .keypadKey:
            return .keypadTap
        case .diagnosticWarning:
            return .submitDiagnostic
        case .challengeCleared, .workshopCompleted:
            return .submitSuccess
        }
    }
}
