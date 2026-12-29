import Foundation
import Observation

/// Whether the player wants to hear and feel the app, and which sounds.
///
/// Kept apart from the shared settings, because sounds and haptics belong to each platform.
@Observable
final class FeedbackSettings {
    var playsSounds: Bool {
        didSet { defaults?.set(playsSounds, forKey: Self.soundsKey) }
    }
    /// Kept only once the player chooses, so another default would reach everybody who never did.
    var soundSet: SoundSet {
        didSet { defaults?.set(soundSet.rawValue, forKey: Self.soundSetKey) }
    }
    var playsHaptics: Bool {
        didSet { defaults?.set(playsHaptics, forKey: Self.hapticsKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults?

    /// - Parameter defaults: `nil` starts with everything on and keeps nothing.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
        playsSounds = defaults?.object(forKey: Self.soundsKey) as? Bool ?? true
        soundSet = defaults?.string(forKey: Self.soundSetKey).flatMap(SoundSet.init) ?? .felt
        playsHaptics = defaults?.object(forKey: Self.hapticsKey) as? Bool ?? true
    }

    // None may have the name of a launch argument, because `UserDefaults` reads those too, also in a release build.
    private static let soundsKey = "playsSounds"
    private static let soundSetKey = "chosenSoundSet"
    private static let hapticsKey = "playsHaptics"
}
