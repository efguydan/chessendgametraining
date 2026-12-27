@preconcurrency import EndgameCore
import SwiftUI

/// Plays one position after another. Owns the view model and what the device has to do meanwhile.
struct PracticeScreen: View {
    @StateObject private var holder: Holder
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.palette) private var palette

    init(services: AppServices, start: PracticeStart) {
        _holder = StateObject(wrappedValue: Holder(services: services, start: start))
    }

    var body: some View {
        ZStack {
            if let model = holder.model {
                PracticeContentView(state: model.state, onAction: model.send)
                    .task(id: model.session) { await model.observe() }
                    .onChange(of: scenePhase) { _, phase in
                        // Until the app is active it is still opening, and the player cannot follow a move.
                        if phase != .inactive { model.send(.setAway(phase == .background)) }
                    }
            } else {
                cannotOpen
            }
        }
        .keepsScreenOn(whileChanging: holder.model?.state)
    }

    private var cannotOpen: some View {
        VStack(spacing: Spacing.large) {
            Text("This position cannot be opened").textStyle(.goal).foregroundStyle(palette.ink)
            SecondaryButton(title: "Go back") { dismiss() }.frame(maxWidth: 200)
        }
        .multilineTextAlignment(.center)
        .padding(Spacing.extraLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.surround.ignoresSafeArea())
    }

    /// Makes the view model once, however often SwiftUI makes this view.
    private final class Holder: ObservableObject {
        let model: PracticeViewModel?

        init(services: AppServices, start: PracticeStart) {
            model = try? PracticeViewModel(services: services, start: start)
        }
    }
}
