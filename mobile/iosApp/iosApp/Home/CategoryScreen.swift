import SwiftUI

/// The positions of one category. Owns the view model.
struct CategoryScreen: View {
    /// Goes to another screen.
    private let open: (Route) -> Void
    @StateObject private var model: CategoryViewModel

    init(services: AppServices, category: Int, open: @escaping (Route) -> Void) {
        self.open = open
        _model = StateObject(wrappedValue: CategoryViewModel(services: services, category: category))
    }

    var body: some View {
        CategoryContentView(
            state: model.state, onAction: model.send, onOpen: { open(model.route(for: $0)) },
            onOpenApproach: { if let route = model.approach { open(route) } }
        )
        .task { await model.observe() }
    }
}
