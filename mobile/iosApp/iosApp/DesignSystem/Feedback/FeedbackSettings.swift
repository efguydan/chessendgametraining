import Foundation
import Observation

/// Whether the player wants to hear and feel the app.
///
/// Kept apart from the shared settings, because sounds and haptics belong to each platform.
@Observable
final class FeedbackSettings {
    var playsSounds: Bool {
        didSet { defaults?.set(playsSounds, forKey: Self.soundsKey) }
    }
    var playsHaptics: Bool {
        didSet { defaults?.set(playsHaptics, forKey: Self.hapticsKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults?

    /// - Parameter defaults: `nil` starts with everything on and keeps nothing.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
        playsSounds = defaults?.object(forKey: Self.soundsKey) as? Bool ?? true
        playsHaptics = defaults?.object(forKey: Self.hapticsKey) as? Bool ?? true
    }

    private static let soundsKey = "playsSounds"
    private static let hapticsKey = "playsHaptics"
}
