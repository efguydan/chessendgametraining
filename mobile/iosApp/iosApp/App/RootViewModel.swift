@preconcurrency import EndgameCore
import Observation

/// Knows how the player wants the whole app to look.
@Observable
final class RootViewModel {
    private(set) var appearance: AppearanceSettings
    @ObservationIgnored private let services: AppServices

    init(services: AppServices) {
        self.services = services
        appearance = services.graph.settingsRepository.settings.value.appearance
    }

    /// Follows the settings until the task is cancelled.
    ///
    /// - Parameter beforeChange: Runs while the old look still shows, so the view can fade away from it.
    func observe(beforeChange: () -> Void) async {
        for await settings in services.graph.settingsRepository.settings where settings.appearance != appearance {
            beforeChange()
            appearance = settings.appearance
        }
    }
}
