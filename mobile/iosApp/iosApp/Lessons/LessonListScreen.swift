import SwiftUI

/// The lessons, by group. Owns the view model.
struct LessonListScreen: View {
    /// Goes to another screen.
    private let open: (Route) -> Void
    @StateObject private var model: LessonListViewModel

    init(services: AppServices, open: @escaping (Route) -> Void) {
        self.open = open
        _model = StateObject(wrappedValue: LessonListViewModel(services: services))
    }

    var body: some View {
        LessonListContentView(state: model.state) { open(.lesson($0)) }
            .task { await model.observe() }
    }
}
