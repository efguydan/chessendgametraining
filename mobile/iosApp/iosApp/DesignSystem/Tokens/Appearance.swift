@preconcurrency import EndgameCore
import SwiftUI

extension View {
    /// Passes the player's theme and pieces down. Use it once, at the root.
    func appearance(_ settings: AppearanceSettings) -> some View {
        modifier(ThemeModifier(settings: settings))
            .preferredColorScheme(settings.mode.colorScheme)
    }
}

/// Fades every window from how it looks now to how it looks after the change that follows.
///
/// The whole window fades, because SwiftUI's animations stop at the edges of a navigation stack.
func fadeToNewAppearance() {
    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
        for window in scene.windows {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = Motion.theme
            window.layer.add(fade, forKey: "appearance")
        }
    }
}

private struct ThemeModifier: ViewModifier {
    let settings: AppearanceSettings
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = settings.theme.palette(for: colorScheme)
        content
            .environment(\.palette, palette)
            .environment(\.pieceStyle, settings.pieces)
            .tint(palette.accent)
    }
}

private extension AppearanceMode {
    /// `nil` follows the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}
