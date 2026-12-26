@preconcurrency import EndgameCore
import SwiftUI

/// Restart, Solve and Hint, or the two answers while the app asks whether to finish an easy win.
struct PracticeTools: View {
    let state: PracticeScreenState
    let remembersAnswer: Bool
    let onAction: (PracticeAction) -> Void

    @State private var isConfirmingRestart = false

    var body: some View {
        FloatingGroup {
            ZStack {
                if state.isAskingToFinish { answers.transition(.opacity) } else { tools.transition(.opacity) }
            }
        }
        // Bars stop growing here, as the system's do. Holding a button shows it large.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(Motion.change, value: state.isAskingToFinish)
        .animation(Motion.change, value: state.canGetHelp)
        .animation(Motion.change, value: state.canRestart)
    }

    private var answers: some View {
        HStack(spacing: Spacing.small) {
            ToolButton(title: "Keep playing", systemImage: "hand.point.up.left") {
                onAction(.answerFinish(accepted: false, remember: remembersAnswer))
            }
            MainActionButton(title: "Finish it", systemImage: "forward.end") {
                onAction(.answerFinish(accepted: true, remember: remembersAnswer))
            }
        }
    }

    private var tools: some View {
        let isSolving = state.activity == .solving
        let isLooking = state.activity == .findingHint
        return HStack(spacing: Spacing.small) {
            ToolButton(title: "Restart", systemImage: "arrow.counterclockwise") {
                if state.losesMovesOnRestart { isConfirmingRestart = true } else { onAction(.restart) }
            }
            .disabled(!state.canRestart)
            .frame(maxWidth: 92)
            .confirmationDialog("Start again?", isPresented: $isConfirmingRestart, titleVisibility: .visible) {
                Button("Restart", role: .destructive) { onAction(.restart) }
            } message: {
                Text("The moves you tried here will be cleared.")
            }

            ToolButton(title: isSolving ? "Stop" : "Solve", systemImage: isSolving ? "stop.fill" : "play") {
                onAction(isSolving ? .stop : .solve)
            }
            .disabled(!state.canGetHelp)
            .frame(maxWidth: 92)

            MainActionButton(title: "Hint", systemImage: "lightbulb", isBusy: isLooking) {
                onAction(isLooking ? .stop : .hint)
            }
            .disabled(!state.canGetHelp || isSolving)
            .accessibilityLabel(isLooking ? "Stop looking for a hint" : "Hint")
        }
    }
}
