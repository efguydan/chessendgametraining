@preconcurrency import EndgameCore
import SwiftUI

/// The practice screen as a function of its state.
struct PracticeContentView: View {
    let state: PracticeScreenState
    let onAction: (PracticeAction) -> Void

    @State private var contentHeight: CGFloat = 0
    @State private var isTouchingBoard = false
    @State private var remembersAnswer = false
    @State private var sheet = ResultSheetPosition()
    /// When the player chose what to do after a game, or came from another screen. The tools then are where another
    /// button was, so for a moment nothing there gets the second half of a double tap.
    @State private var toolsCameAt: ContinuousClock.Instant?
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let arrangement = PracticeArrangement(size)
            let safeArea = proxy.safeAreaInsets
            let sides = arrangement == .wide ? PracticeLayout.Sides(viewport: size, safeArea: safeArea) : nil
            // A phone has no place of its own for the result, which comes up in a sheet.
            let usesSheet = arrangement == .phone
            let reachesEdges = arrangement.boardReachesEdges(safeArea: safeArea)
            // The controls would stick out behind the panel.
            let givesWay = state.result != nil && !usesSheet
            ScrollView {
                // In a lesson the status is often a sentence of two lines, which needs some air.
                PracticeLayout(viewport: size, safeArea: safeArea, statusRoom: state.isInLesson ? 52 : 40) {
                    GoalLabel(
                        goal: state.goal, progress: state.progress, player: state.player,
                        hasRoomToWrap: arrangement != .phone
                    )
                        .modifier(HiddenByResult(isHidden: givesWay && sides?.isRoomy != true))
                    BoardView(content: state.board, onTouch: { isTouchingBoard = $0 }) { onAction(.board($0)) }
                        .clipShape(.rect(cornerRadius: reachesEdges ? 0 : Radius.board))
                        .pieceDragsWinOverSwipingBack { point, size in
                            let geometry = BoardGeometry(side: size.width, isFlipped: state.board.isFlipped)
                            return geometry.square(at: point).map(state.board.canPickUp) ?? false
                        }
                    MoveStrip(
                        moves: state.strip, currentMove: state.currentMove, premoves: state.premoves,
                        canStepBack: state.canStepBack, canStepForward: state.canStepForward,
                        onStep: { onAction(.step($0)) }, onRemove: { onAction(.removeMove($0)) },
                        onRemovePremove: { onAction(.removePremove($0)) }
                    )
                    .modifier(HiddenByResult(isHidden: givesWay, sheet: sheet))
                    StatusView(
                        status: state.status, isAsking: state.isAskingToFinish,
                        alignment: arrangement == .tall ? .leading : .center, remembersAnswer: $remembersAnswer
                    ) { onAction(.requestReply) }
                    .modifier(HiddenByResult(isHidden: givesWay, sheet: sheet))
                    PracticeTools(
                        state: state, remembersAnswer: remembersAnswer, onAction: onAction, onWayOn: leaveResult
                    )
                    .allowsHitTesting(toolsCameAt == nil && !state.awaitsChoice)
                    .modifier(HiddenByResult(isHidden: givesWay, sheet: sheet))
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(isTouchingBoard || contentHeight <= size.height + 1)
            .accessibilityHidden(givesWay)
            .overlay(alignment: arrangement == .wide ? .bottomTrailing : .bottom) {
                ZStack(alignment: .bottom) {
                    if !usesSheet, let result = state.result {
                        ResultPanel(result: result, hasNext: state.hasNext, onAction: leaveResult)
                            .transition(ResultTransition(reduceMotion: reduceMotion))
                    }
                }
                .modifier(ResultPlace(sides: sides, size: size, bottomInset: safeArea.bottom))
                .animation(Motion.sheet, value: state.result)
            }
            .resultSheet(
                usesSheet ? state.result : nil, position: sheet, hasNext: state.hasNext,
                bottomInset: safeArea.bottom, onAction: leaveResult, onClose: { onAction(.closeResult) }
            )
        }
        .onAppear { toolsCameAt = .now }
        .task(id: toolsCameAt) {
            guard toolsCameAt != nil, (try? await Task.sleep(for: Motion.buttonRest)) != nil else { return }
            toolsCameAt = nil
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(state.title, subtitle: state.subtitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PracticeMenu(state: state, isBehindSheet: sheet.isUp, onAction: onAction)
            }
        }
    }

    /// Does what the player chose after a game. The tools then come out from behind the result, or Hint comes back.
    private func leaveResult(_ action: PracticeAction) {
        guard toolsCameAt == nil else { return }
        toolsCameAt = .now
        onAction(action)
    }
}

/// In the place of the controls when they are beside the board, and otherwise at the bottom of the screen.
private struct ResultPlace: ViewModifier {
    let sides: PracticeLayout.Sides?
    let size: CGSize
    let bottomInset: CGFloat

    func body(content: Content) -> some View {
        if let sides {
            content
                .frame(width: sides.column)
                .frame(maxHeight: size.height - sides.bottom, alignment: .bottom)
                .padding(.trailing, size.width - sides.columnX - sides.column)
                .padding(.bottom, sides.bottom)
        } else {
            content
                .frame(maxWidth: 460, maxHeight: size.height + bottomInset, alignment: .bottom)
                .padding(.horizontal, Spacing.small)
                // Close to the edge of the screen, whose corners it follows.
                .padding(.bottom, Spacing.small - bottomInset)
        }
    }
}

private struct HiddenByResult: ViewModifier {
    let isHidden: Bool
    /// Also hides the view while this lies over a part of it, because half of it would be no use.
    var sheet: ResultSheetPosition?

    @State private var bottom: CGFloat = 0

    func body(content: Content) -> some View {
        let isHidden = isHidden || sheet?.covers(bottom) == true
        content
            .opacity(isHidden ? 0 : 1)
            .animation(Motion.change, value: isHidden)
            .accessibilityHidden(isHidden)
            .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).maxY }) { bottom = $0 }
    }
}

/// Rises from below, or only fades with Reduce Motion.
private struct ResultTransition: Transition {
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .offset(y: phase.isIdentity || reduceMotion ? 0 : 160)
    }
}

/// Who plays, for what, and how it went before.
private struct GoalLabel: View {
    let goal: String
    let progress: PracticeProgress
    let player: Side
    /// The board keeps its place when the text takes another line.
    let hasRoomToWrap: Bool

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: Spacing.medium) {
            // Very large text needs the room.
            if !dynamicTypeSize.isAccessibilitySize {
                PieceTile(piece: Piece(kind: .king, side: player))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(goal)
                    .textStyle(.goal)
                    .foregroundStyle(palette.ink)
                progressLine
                    .textStyle(.detail)
                    .foregroundStyle(palette.inkSecondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(progress.spoken ?? progress.text)
            }
            .contentTransition(.opacity)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Motion.change, value: goal)
        .animation(Motion.change, value: progress)
        .accessibilityElement(children: .combine)
    }

    /// On a phone it stays on one line with a composer, so that the board has the same place in every position. Two
    /// long names may lose a few letters for it. Larger text takes a second line if even the shortest form needs it.
    @ViewBuilder private var progressLine: some View {
        if hasRoomToWrap {
            Text(progress.text)
        } else {
            ViewThatFits(in: .horizontal) {
                ForEach(progress.lines, id: \.self) { Text($0).lineLimit(1) }
                if let names = progress.composer.last, dynamicTypeSize <= .large {
                    HStack(spacing: Spacing.tight) {
                        Text("\(names).")
                        Text(progress.result).layoutPriority(1)
                    }
                    .lineLimit(1)
                } else {
                    Text(progress.text)
                }
            }
        }
    }
}
