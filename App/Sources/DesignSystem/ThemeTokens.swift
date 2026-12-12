import SwiftUI

/// Exact visual design tokens derived from `Circuit99_UI_Kit/design-tokens.json`.
public enum ThemeTokens: Sendable {
    // MARK: - Core Palette
    /// `#181710` — Warm dark brass-black background for Elevator, Completion, and Settings.
    public static let elevatorBackground = Color(hex: 0x181710)
    /// `#0D121C` — Deep slate-navy background for active Engineering Challenge screens.
    public static let gameplayBackground = Color(hex: 0x0D121C)
    /// `#111210` — Charcoal-obsidian background for The Tower directory sheet.
    public static let directoryBackground = Color(hex: 0x111210)
    /// `#D2B477` — Primary brushed-brass accent (CTAs, active floor badge, stars, selection).
    public static let brass = Color(hex: 0xD2B477)
    /// `#A28C61` — Muted brass accent (borders, header icons, completed floor rings, captions).
    public static let mutedBrass = Color(hex: 0xA28C61)
    /// `#F1E3C3` — Warm ivory cream for primary headings, body text, and slider thumbs.
    public static let cream = Color(hex: 0xF1E3C3)
    /// `#9B9D98` — Cool muted slate for secondary copy and subtle metadata.
    public static let secondaryText = Color(hex: 0x9B9D98)
    /// `#7CE0BA` — Scientific mint signal color for energized circuits and live readouts.
    public static let signal = Color(hex: 0x7CE0BA)
    /// `#FFB454` — Instrument amber for floor indicator digits and non-punitive diagnostics.
    public static let displayAmber = Color(hex: 0xFFB454)
    /// `#303630` — Inactive track, de-energized schematic wires, and locked future sectors.
    public static let inactiveComponent = Color(hex: 0x303630)

    // MARK: - Derived Surface & Border Tokens
    /// Dark warm surface for cards on `#181710` / `#111210` backdrops (e.g., Completion formula card, Settings rows).
    public static let warmCardSurface = Color(hex: 0x1F1C14)
    /// Dark slate surface for cards and drawers on `#0D121C` gameplay backdrop.
    public static let gameplayCardSurface = Color(hex: 0x131A26)
    /// Subtle warm-tinted dark surface for restrained amber diagnostic banners.
    public static let diagnosticCardSurface = Color(hex: 0x191713)
    /// Deep recessed screen background inside the elevator floor indicator pill.
    public static let indicatorPanelBackground = Color(hex: 0x090805)
    /// Recessed channel inside the double-bordered elevator shaft frame.
    public static let doorChannelBackground = Color(hex: 0x0C0B08)
    /// High-contrast dark ink used on solid `#D2B477` brass primary buttons and current floor badges.
    public static let obsidianInk = Color(hex: 0x14120C)
    /// Subtle brass sheen highlight for brushed door panels and primary buttons.
    public static let brassHighlight = Color(hex: 0xE2C88F)
    /// Deep bronze tone for brushed-brass door edge shadows.
    public static let brassShadow = Color(hex: 0x4A3D26)
    /// Mid-tone brushed bronze used across elevator door gradients.
    public static let brassMid = Color(hex: 0x8F764B)

    // MARK: - Spacing & Sizing Constants (Points)
    public static let spacingXS: CGFloat = 8
    public static let spacingSM: CGFloat = 12
    public static let spacingMD: CGFloat = 16
    public static let spacingLG: CGFloat = 24
    public static let spacingXL: CGFloat = 32

    public static let outerPadding: CGFloat = 24
    public static let primaryButtonHeight: CGFloat = 56
    public static let minimumTouchTarget: CGFloat = 44
    public static let cornerRadius: CGFloat = 12
}

extension Color {
    /// Initializes an sRGB `Color` from a 24-bit RGB hex literal (e.g. `0xD2B477`).
    public init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
