@preconcurrency import EndgameCore
import SwiftUI

/// How to approach the positions of a subcategory. Owns the view model.
struct ApproachScreen: View {
    /// Goes to another screen.
    private let open: (Route) -> Void
    @StateObject private var model: ApproachViewModel
    @Environment(\.dismiss) private var dismiss

    init(services: AppServices, subcategory: SubcategoryId, game: PositionId?, open: @escaping (Route) -> Void) {
        self.open = open
        _model = StateObject(
            wrappedValue: ApproachViewModel(services: services, subcategory: subcategory, game: game)
        )
    }

    var body: some View {
        ApproachContentView(state: model.state) { action in
            if let route = model.route(for: action) {
                open(route)
            } else if action == .main {
                dismiss()
            } else {
                model.send(action)
            }
        }
        .task { await model.observe() }
    }
}
