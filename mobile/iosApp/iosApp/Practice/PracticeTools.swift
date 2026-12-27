@preconcurrency import EndgameCore
import SwiftUI

/// Restart, Solve and Hint, or the two answers while the player is asked something. Hint makes room for a button that
/// clears the premoves while there are any.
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
                switch state.question {
                case .easyWin:
                    answers(no: "Keep playing", yes: "Finish it", systemImage: "forward.end") {
                        onAction(.answerFinish(accepted: $0, remember: remembersAnswer))
                    }
                case .draw(let canAccept):
                    answers(no: "Play on", yes: "Accept", systemImage: "checkmark", canSayYes: canAccept) {
                        onAction(.answerDraw(accepted: $0))
                    }
                case nil:
                    tools.transition(.opacity)
                }
            }
        }
        // Bars stop growing here, as the system's do. Holding a button shows it large.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(Motion.change, value: state.question)
        .animation(Motion.change, value: [state.canUseSolve, state.canUseHint])
        .animation(Motion.change, value: state.premoves.count)
        .animation(Motion.change, value: state.canRestart)
        .animation(Motion.change, value: state.hintTitle)
        .animation(Motion.change, value: state.wayOn)
    }

    /// - Parameter systemImage: Belongs to the answer yes. The other one always goes on with the game.
    private func answers(
        no: String, yes: String, systemImage: String, canSayYes: Bool = true, onAnswer: @escaping (Bool) -> Void
    ) -> some View {
        HStack(spacing: Spacing.small) {
            ToolButton(title: no, systemImage: "hand.point.up.left") { onAnswer(false) }
            MainActionButton(title: yes, systemImage: systemImage) { onAnswer(true) }.disabled(!canSayYes)
        }
        .transition(.opacity)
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
