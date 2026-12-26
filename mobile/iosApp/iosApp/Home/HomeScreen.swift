import SwiftUI

/// Where the app starts. Owns the view model.
struct HomeScreen: View {
    /// Goes to another screen.
    private let open: (Route) -> Void
    @StateObject private var model: HomeViewModel

    init(services: AppServices, open: @escaping (Route) -> Void) {
        self.open = open
        _model = StateObject(wrappedValue: HomeViewModel(services: services))
    }

    var body: some View {
        HomeContentView(state: model.state) { action in
            if let route = model.route(for: action) { open(route) }
        }
        .task { await model.observe() }
    }
}
