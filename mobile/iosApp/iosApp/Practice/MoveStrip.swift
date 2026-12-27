@preconcurrency import EndgameCore
import SwiftUI

/// The moves of the current line and the premoves after them, with buttons to step through the line.
struct MoveStrip: View {
    let moves: [MoveStripItem]
    let currentMove: Int32?
    let premoves: [PremoveItem]
    let canStepBack: Bool
    let canStepForward: Bool
    let onAction: (PracticeAction) -> Void

    /// How wide the line is once everything new is in its place.
    @State private var width: CGFloat = 0
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            stepButton("Previous move", systemImage: "chevron.left", isEnabled: canStepBack) { onAction(.stepBack) }
            if moves.isEmpty, premoves.isEmpty {
                Text("Starting position")
                    .textStyle(.detail)
                    .foregroundStyle(palette.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
            } else {
                line.transition(.opacity)
            }
            stepButton("Next move", systemImage: "chevron.right", isEnabled: canStepForward) { onAction(.stepForward) }
        }
        .padding(.horizontal, 5)
        .frame(minHeight: 54)
        .floatingSurface(.control, in: .rect(cornerRadius: Radius.button))
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .animation(Motion.change, value: moves)
        .animation(Motion.change, value: currentMove)
        .animation(Motion.change, value: premoves)
        .animation(Motion.change, value: [canStepBack, canStepForward])
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Moves")
    }

    private var line: some View {
        GeometryReader { proxy in
            ScrollViewReader { scroll in
                ScrollView(.horizontal) {
                    HStack(spacing: 2) {
                        ForEach(moves) { move in
                            MoveCell(move: move, isCurrent: move.id == currentMove, onAction: onAction)
                                .transition(.opacity)
                        }
                        ForEach(premoves) { premove in
                            PremoveCell(premove: premove, isLast: premove == premoves.last) {
                                onAction(.removePremove(premove.id))
                            }
                            .padding(.leading, premove == premoves.first ? Spacing.tight : 1)
                            .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, Spacing.small)
                    .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
                    .id(Self.content)
                    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                // Keeps the end in view while the strip gets longer.
                .defaultScrollAnchor(showsEnd ? .trailing : nil)
                // Since iOS 27 the anchor ignores a line that grows by less than half a point, and so misses the last
                // steps of every animation.
                .background {
                    AnimationSteps(of: width) { old, new in if new > old, showsEnd { show(in: scroll) } }
                        .animation(Motion.change, value: width)
                }
                .mask { edgeFade }
                .onChange(of: shown, initial: true) { old, new in
                    // An animated scroll goes to where the end was before the strip got longer, and leaves the newest
                    // move out of view. The first time, there is nothing to scroll from.
                    let isStep = old.moves == new.moves && old.premoves == new.premoves && old.move != new.move
                    withAnimation(isStep || !showsEnd ? Motion.change : nil) { show(in: scroll) }
                }
            }
        }
    }

    /// Brings the shown move into view, or the end when that is where it is.
    private func show(in scroll: ScrollViewProxy) {
        if showsEnd {
            scroll.scrollTo(Self.content, anchor: .trailing)
        } else if let move = currentMove ?? moves.first?.id {
            scroll.scrollTo(move, anchor: .center)
        }
    }

    /// The player looks at the last move, or has premoves after it.
    private var showsEnd: Bool { !premoves.isEmpty || (currentMove != nil && currentMove == moves.last?.id) }

    private static let content = "moves"

    /// What decides where to scroll to.
    private struct Shown: Equatable {
        let move: Int32?
        let moves: [Int32]
        let premoves: [PremoveItem.ID]
    }

    private var shown: Shown { Shown(move: currentMove, moves: moves.map(\.id), premoves: premoves.map(\.id)) }

    /// Shows that there is more to scroll to.
    private var edgeFade: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 10)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 10)
        }
    }

    private func stepButton(
        _ title: String, systemImage: String, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.ink)
                .opacity(isEnabled ? 1 : 0.35)
                .frame(width: ControlSize.touch, height: ControlSize.touch)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(title)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
    }
}

/// Reports every step of an animated value, from the old one to the new one.
private struct AnimationSteps: View, Animatable {
    var animatableData: CGFloat
    let onStep: (CGFloat, CGFloat) -> Void

    init(of value: CGFloat, onStep: @escaping (CGFloat, CGFloat) -> Void) {
        animatableData = value
        self.onStep = onStep
    }

    var body: some View { Color.clear.onChange(of: animatableData, onStep) }
}

/// A move that waits for the opponent's reply. A tap removes it and what follows.
private struct PremoveCell: View {
    let premove: PremoveItem
    let isLast: Bool
    let onRemove: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: Spacing.tight) {
                Text(premove.san).textStyle(.premove)
                if isLast {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).transition(.opacity)
                }
            }
            .foregroundStyle(palette.inkSecondary)
            .fixedSize()
            .padding(.horizontal, Spacing.small)
            .padding(.vertical, 2)
            .frame(minHeight: 34)
            .overlay {
                RoundedRectangle(cornerRadius: Radius.move)
                    .strokeBorder(palette.premoveOutline, style: StrokeStyle(lineWidth: 1.5, dash: [4.5, 3]))
            }
            .frame(minHeight: ControlSize.touch)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(premove.spoken)
        .accessibilityHint(isLast ? "Removes it" : "Removes it and what follows")
    }
}

private struct MoveCell: View {
    let move: MoveStripItem
    let isCurrent: Bool
    let onAction: (PracticeAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            if let number = move.number {
                Text(number)
                    .textStyle(.detail)
                    .foregroundStyle(palette.inkSecondary)
                    .fixedSize()
                    .padding(.leading, Spacing.tight)
                    .padding(.trailing, 2)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 0) {
                moveButton
                if !move.alternatives.isEmpty { alternatives }
            }
            .background {
                RoundedRectangle(cornerRadius: Radius.move)
                    .fill(palette.chosen)
                    .padding(.vertical, 4)
                    .opacity(isCurrent ? 1 : 0)
            }
        }
    }

    private var moveButton: some View {
        Button { onAction(.goToMove(move.id)) } label: {
            Text(move.san)
                .textStyle(.move)
                .foregroundStyle(move.isPlayed ? palette.ink : palette.inkSecondary)
                .fixedSize()
                .padding(.leading, 9)
                .padding(.trailing, move.alternatives.isEmpty ? 9 : 2)
                .frame(minHeight: ControlSize.touch)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(move.spoken)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityAction(named: "Remove this move and what follows") { onAction(.removeMove(move.id)) }
        .contextMenu { removeButton(move.id, san: move.san) }
    }

    private var alternatives: some View {
        Menu {
            Section("Moves you tried here") {
                ForEach(move.alternatives) { tried in
                    Button { onAction(.goToMove(tried.id)) } label: {
                        if tried.id == move.id {
                            Label(tried.san, systemImage: "checkmark")
                        } else {
                            Text(tried.san)
                        }
                    }
                    .accessibilityLabel(tried.spoken)
                }
            }
            removeButton(move.id, san: move.san)
        } label: {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.solved)
                .padding(.trailing, 7)
                .frame(minWidth: 32, minHeight: ControlSize.touch, alignment: .leading)
                .contentShape(.rect)
        }
        .accessibilityLabel("\(move.alternatives.count) moves tried instead of \(move.spoken)")
    }

    private func removeButton(_ id: Int32, san: String) -> some View {
        Button("Remove \(san) and what follows", systemImage: "trash", role: .destructive) {
            onAction(.removeMove(id))
        }
    }
}
