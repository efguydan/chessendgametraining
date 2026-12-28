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
        return ToolRow {
            ToolButton(title: "Restart", systemImage: "arrow.counterclockwise") {
                if state.losesMovesOnRestart { isConfirmingRestart = true } else { onAction(.restart) }
            }
            .disabled(!state.canRestart)
            .confirmationDialog("Start again?", isPresented: $isConfirmingRestart, titleVisibility: .visible) {
                Button("Restart", role: .destructive) { onAction(.restart) }
            } message: {
                Text("The moves you tried here will be cleared.")
            }

            ToolButton(title: isSolving ? "Stop" : "Solve", systemImage: isSolving ? "stop.fill" : "play") {
                onAction(isSolving ? .stop : .solve)
            }
            .disabled(!state.canUseSolve)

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

/// Two tools of the same width, and the main button in the rest of the row. Where that is little, the tools give up
/// width first, because their words are short. In a very small window all three are the same.
nonisolated struct ToolRow: Layout {
    /// An iPhone SE on its side, with iOS 18, has just enough for all three.
    static func toolWidth(in width: CGFloat) -> CGFloat {
        let rest = width - 2 * Spacing.small
        return min(92, max((rest - 124) / 2, min(64, rest / 3)))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 350, height: 0)).width
        // The main button does not count. Two lines in it shrink instead, or else the board would have to, whenever the
        // button changes its words.
        let heights = zip(subviews, widths(in: width)).dropLast().map {
            $0.sizeThatFits(ProposedViewSize(width: $1, height: proposal.height)).height
        }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, widths(in: bounds.width)) {
            view.place(
                at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
            x += width + Spacing.small
        }
    }

    private func widths(in width: CGFloat) -> [CGFloat] {
        let tool = Self.toolWidth(in: width)
        return [tool, tool, max(0, width - 2 * (tool + Spacing.small))]
    }
}
