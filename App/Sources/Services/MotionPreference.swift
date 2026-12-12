import SwiftUI
import UIKit
import Circuit99Engine

@MainActor
enum MotionPreference {
    static func shouldReduceMotion(
        overrideSetting: Bool,
        environmentReduceMotion: Bool? = nil
    ) -> Bool {
        if overrideSetting {
            return true
        }
        if let environmentReduceMotion {
            return environmentReduceMotion
        }
        return UIAccessibility.isReduceMotionEnabled
    }

    static func shouldReduceMotion(
        settings: PlayerSettingsDTO,
        environmentReduceMotion: Bool? = nil
    ) -> Bool {
        shouldReduceMotion(
            overrideSetting: settings.reduceMotionOverride,
            environmentReduceMotion: environmentReduceMotion
        )
    }

    static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
