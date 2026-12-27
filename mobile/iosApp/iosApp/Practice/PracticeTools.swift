@preconcurrency import EndgameCore
import SwiftUI

/// Restart, Solve and Hint, or the two answers while the app asks whether to finish an easy win. Hint makes room for a
/// button that clears the premoves while there are any.
struct PracticeTools: View {
    let state: PracticeScreenState
    let remembersAnswer: Bool
    let onAction: (PracticeAction) -> Void
    /// Does what the main button offers after a game.
    let onWayOn: (PracticeAction) -> Void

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
        .animation(Motion.change, value: [state.canUseSolve, state.canUseHint])
        .animation(Motion.change, value: state.premoves.count)
        .animation(Motion.change, value: state.canRestart)
        .animation(Motion.change, value: state.hintTitle)
        .animation(Motion.change, value: state.wayOn)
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
            .disabled(!state.canUseSolve)
            .frame(maxWidth: 92)

            ZStack {
                if !state.premoves.isEmpty {
                    clear.transition(.opacity)
                } else if let wayOn = state.wayOn {
                    MainActionButton(title: PracticePresentation.title(of: wayOn)) { onWayOn(wayOn.action) }
                        .transition(.opacity)
                } else {
                    hint.transition(.opacity)
                }
            }
        }
    }

    private var hint: some View {
        let isLooking = state.activity == .findingHint
        return MainActionButton(title: state.hintTitle, systemImage: "lightbulb", isBusy: isLooking) {
            onAction(isLooking ? .stop : .hint)
        }
        .disabled(!state.canUseHint)
        .accessibilityLabel(isLooking ? "Stop looking for a hint" : state.hintTitle)
    }

    private var clear: some View {
        let count = state.premoves.count
        return HoldButton(title: count == 1 ? "Clear premove" : "Clear \(count) premoves", systemImage: "xmark") {
            onAction(.holdPremoves($0))
        } action: {
            onAction(.clearPremoves)
        }
        .appearsInPlace()
    }
}
