import SwiftUI

/// A lesson as a function of its state.
struct LessonContentView: View {
    let state: LessonScreenState
    let onAction: (LessonAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            // In a window that is nearly square, the text beside the board would be too narrow to read.
            let isWide = PracticeArrangement(proxy.size) == .wide
                && PracticeLayout.Sides(viewport: proxy.size).column >= 300
            ZStack {
                if isWide {
                    LessonColumns(state: state, viewport: proxy.size, onAction: onAction).transition(.opacity)
                } else {
                    LessonPage(state: state, viewport: proxy.size, onAction: onAction).transition(.opacity)
                }
            }
            .animation(Motion.change, value: isWide)
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(state.title)
    }
}

/// Everything below each other, in one column that is narrow enough to read.
private struct LessonPage: View {
    let state: LessonScreenState
    let viewport: CGSize
    let onAction: (LessonAction) -> Void

    var body: some View {
        // On an iPad the column has its own width, and the board rounded corners as in practice.
        let isPhone = PracticeArrangement(viewport) == .phone
        let width = isPhone ? viewport.width : min(600, viewport.width - 2 * Spacing.large)
        // The line, its note and the button need 216 below the board. A low window gets a smaller board for that.
        let room = viewport.height - 216
        let fillsWidth = isPhone && room >= width
        let board = fillsWidth ? width : min(width, max(160, room - Spacing.medium))
        ScrollView {
            VStack(spacing: 0) {
                LessonBoard(content: state.board)
                    .clipShape(.rect(cornerRadius: fillsWidth ? 0 : Radius.board))
                    .frame(width: board, height: board)
                    .padding(.top, fillsWidth ? 0 : Spacing.medium)
                LessonSteps(state: state, onAction: onAction)
                    .padding(.top, Spacing.medium)
                    .padding(.horizontal, isPhone ? Spacing.medium : 0)
                LessonText(state: state, onAction: onAction)
                    .padding(.horizontal, isPhone ? Spacing.large : 0)
            }
            .frame(width: width)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LessonMainButton(step: state.main, onAction: onAction)
                .padding(.bottom, Spacing.small)
                .frame(width: isPhone ? width - 2 * Spacing.large : width)
                .modifier(FadesWhatIsBehind())
        }
    }
}

/// The board on one side, and everything else on the other.
private struct LessonColumns: View {
    let state: LessonScreenState
    let viewport: CGSize
    let onAction: (LessonAction) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let sides = PracticeLayout.Sides(viewport: viewport)
        // The line and its note stay in view where there is enough height for that.
        let keepsSteps = sides.isRoomy && !dynamicTypeSize.isAccessibilitySize
        HStack(alignment: .top, spacing: sides.margin) {
            LessonBoard(content: state.board)
                .clipShape(.rect(cornerRadius: Radius.board))
                .frame(width: sides.board, height: sides.board)
                .padding(.top, sides.top)
            VStack(spacing: 0) {
                if keepsSteps { LessonSteps(state: state, onAction: onAction).padding(.top, sides.top) }
                ScrollView {
                    VStack(spacing: 0) {
                        if !keepsSteps { LessonSteps(state: state, onAction: onAction).padding(.top, sides.top) }
                        LessonText(state: state, onAction: onAction).padding(.top, keepsSteps ? Spacing.small : 0)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    LessonMainButton(step: state.main, onAction: onAction)
                        .padding(.bottom, sides.bottom)
                        .modifier(FadesWhatIsBehind())
                }
                .modifier(FadesAtTop(isOn: keepsSteps))
                // The text starts below the fade, which takes its room from the note.
                .padding(.top, keepsSteps ? -Spacing.small : 0)
            }
            .frame(width: sides.column)
        }
        .padding(.leading, sides.boardX)
    }
}

/// The board of the main line, only to look at.
private struct LessonBoard: View {
    let content: BoardContent

    var body: some View {
        BoardView(content: content) { _ in }
            // A finger on it scrolls the page.
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Chess board. \(content.position.spokenPosition)")
            .accessibilityAddTraits(.isImage)
    }
}

/// Steps through the main line, with a note on the shown position.
private struct LessonSteps: View {
    let state: LessonScreenState
    let onAction: (LessonAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            MoveStrip(
                moves: state.strip, currentMove: state.currentMove, canStepBack: state.canStepBack,
                canStepForward: state.canStepForward, onStep: { onAction(.step($0)) }
            )
            ZStack {
                // There is always room for the longest note, so nothing below moves.
                ForEach(Array(state.notes.enumerated()), id: \.offset) { text($1).hidden() }
                text(state.note)
                    .contentTransition(.opacity)
                    .accessibilityLabel(state.note.spoken)
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: 72)
            .animation(Motion.change, value: state.note)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func text(_ note: LessonNote) -> some View {
        Text(note.text)
            .textStyle(note.isAboutTheMove ? .detail : .status)
            .foregroundStyle(note.isAboutTheMove ? palette.inkSecondary : palette.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The explanation, the typical mistake and the positions.
private struct LessonText: View {
    let state: LessonScreenState
    let onAction: (LessonAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            if let names = state.otherNames {
                Text(names).textStyle(.detail).foregroundStyle(palette.inkSecondary)
            }
            ForEach(Array(state.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph).textStyle(.body).lineSpacing(4).foregroundStyle(palette.ink)
            }
            MistakeCard(mistake: state.mistake)
            positions
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Spacing.tight)
        .padding(.bottom, Spacing.small)
    }

    private var positions: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Side by side, or below each other when the text is too large for that.
            ViewThatFits(in: .horizontal) {
                HStack {
                    SectionTitle("Positions")
                    Spacer()
                    solved
                }
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("Positions")
                    solved
                }
                .padding(.vertical, Spacing.small)
            }
            .lineLimit(1)
            .frame(minHeight: 54)
            RowGroup {
                ForEach(state.positions) { position in
                    if position.id > 0 { RowDivider() }
                    LinkRow(
                        number: RowNumber(number: position.id + 1, isDone: position.isSolved),
                        title: position.title, detail: position.goal, value: position.isSolved ? "Solved" : nil
                    ) { onAction(.openPosition(position.id)) }
                    .accessibilityLabel(LessonPresentation.spoken(position))
                }
            }
        }
        .animation(Motion.change, value: state.positions)
    }

    private var solved: some View {
        Text(BrowsePresentation.solved(state.solvedCount, of: state.positions.count))
            .textStyle(.detail)
            .foregroundStyle(palette.inkSecondary)
            .contentTransition(.opacity)
    }
}

private struct MistakeCard: View {
    let mistake: LessonMistake

    @Environment(\.palette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Very large text needs the width.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.medium))
        let start = Text(mistake.start).font(TextStyle.strongBody.font(isBold: legibilityWeight == .bold))
        layout {
            Image(systemName: "exclamationmark.triangle")
                .textStyle(.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(palette.missed)
                .accessibilityHidden(true)
            Text("\(start)\(mistake.rest)")
                .textStyle(.body)
                .lineSpacing(3)
                .foregroundStyle(palette.ink)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card, in: .rect(cornerRadius: Radius.group))
    }
}

private struct LessonMainButton: View {
    let step: LessonMainStep
    let onAction: (LessonAction) -> Void

    var body: some View {
        MainActionButton(title: LessonPresentation.title(of: step)) { onAction(.main) }
            // Bars stop growing here, as the system's do. Holding a button shows it large.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .animation(Motion.change, value: step)
    }
}

/// Lets a page fade out where it scrolls under something that stays.
private struct FadesAtTop: ViewModifier {
    let isOn: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if isOn {
            content.mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: Spacing.medium)
                    Color.black
                }
                // Not the shadow of the button.
                .padding(.horizontal, -Spacing.large)
            }
        } else {
            content
        }
    }
}

/// Lets a page fade out before it reaches a button that floats over its end.
private struct FadesWhatIsBehind: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .padding(.top, Spacing.extraLarge)
            .frame(maxWidth: .infinity)
            .background {
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [palette.surround.opacity(0), palette.surround], startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: Spacing.extraLarge)
                    palette.surround
                }
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
    }
}
