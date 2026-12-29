import SwiftUI

/// Applies the player's look and holds the navigation.
struct RootView: View {
    let services: AppServices
    @State private var model: RootViewModel
    @State private var path: [Route]
    /// When a screen last took the place of the one before. The system has no transition for that, so it does not keep
    /// touches away either.
    @State private var replacedAt: ContinuousClock.Instant?

    init(services: AppServices, path: [Route] = []) {
        self.services = services
        _model = State(initialValue: RootViewModel(services: services))
        _path = State(initialValue: path)
    }

    var body: some View {
        NavigationStack(path: $path) {
            HomeScreen(services: services) { open($0, from: nil) }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .category(let category):
                        CategoryScreen(services: services, category: category) { open($0, from: route) }
                    case .lessons:
                        LessonListScreen(services: services) { open($0, from: route) }
                    case .lesson(let id):
                        // The next lesson takes the place of this one, where the system has no transition.
                        ZStack {
                            LessonScreen(services: services, lesson: id) { open($0, from: route) }
                                .id(id)
                                .transition(.opacity)
                        }
                        .animation(Motion.change, value: id)
                        .onChange(of: id) { AccessibilityNotification.ScreenChanged().post() }
                    case .approach(let subcategory, let game):
                        ApproachScreen(services: services, subcategory: subcategory, game: game) {
                            open($0, from: route)
                        }
                    case .practice(let start):
                        PracticeScreen(services: services, start: start) { open($0, from: route) }
                    case .settings:
                        SettingsScreen(services: services)
                    }
                }
        }
        .softScrollEdges()
        .appearance(model.appearance)
        .task { await model.observe(beforeChange: fadeToNewAppearance) }
        .onAppear { services.rehearsal?.start() }
    }

    /// Ignores a second tap on a screen that is already being covered, or that has just been replaced.
    private func open(_ route: Route, from current: Route?) {
        guard path.last == current else { return }
        if let replacedAt, .now - replacedAt < Motion.buttonRest { return }
        let next = path.opening(route)
        if next.count == path.count { replacedAt = .now }
        path = next
    }
}
