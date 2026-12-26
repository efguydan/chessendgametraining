@preconcurrency import EndgameCore
import SwiftUI

/// Applies the player's look and holds the navigation.
struct RootView: View {
    let services: AppServices
    @State private var appearance: AppearanceSettings
    @State private var path: [Route]

    init(services: AppServices, path: [Route] = []) {
        self.services = services
        _appearance = State(initialValue: services.graph.settingsRepository.settings.value.appearance)
        _path = State(initialValue: path)
    }

    var body: some View {
        NavigationStack(path: $path) {
            HomeScreen(services: services) { open($0, from: nil) }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .category(let category):
                        CategoryScreen(services: services, category: category) { open($0, from: route) }
                    case .practice(let start):
                        PracticeScreen(services: services, start: start)
                    case .settings:
                        SettingsScreen(services: services)
                    }
                }
        }
        .appearance(appearance)
        .task {
            for await settings in services.graph.settingsRepository.settings {
                guard settings.appearance != appearance else { continue }
                fadeToNewAppearance()
                appearance = settings.appearance
            }
        }
    }

    /// Ignores a second tap on a screen that is already being covered.
    private func open(_ route: Route, from current: Route?) {
        guard path.last == current else { return }
        path.append(route)
    }
}
