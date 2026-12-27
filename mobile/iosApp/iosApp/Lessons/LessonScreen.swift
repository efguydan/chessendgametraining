import SwiftUI

/// One lesson. Owns the view model.
struct LessonScreen: View {
    /// Goes to another screen.
    private let open: (Route) -> Void
    @StateObject private var model: LessonViewModel

    init(services: AppServices, lesson: String, open: @escaping (Route) -> Void) {
        self.open = open
        _model = StateObject(wrappedValue: LessonViewModel(services: services, lesson: lesson))
    }

    var body: some View {
        LessonContentView(state: model.state) { action in
            if let route = model.route(for: action) { open(route) } else { model.send(action) }
        }
        .task { await model.observe() }
    }
}
