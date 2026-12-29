import SwiftUI

/// A board with a line of moves to step through, a text to read, and a button that stays in view. A lesson is such a
/// page, and so is a short lesson.
struct LessonPage<Content: View>: View {
    let line: LessonLineState
    let buttonTitle: String
    let onStep: (MoveStep) -> Void
    let onMain: () -> Void
    /// The parts of the text, below each other.
    @ViewBuilder let text: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { proxy in
            let safeArea = proxy.safeAreaInsets
            let arrangement = LessonArrangement(proxy.size, safeArea: safeArea, textSize: dynamicTypeSize)
            ZStack {
                switch arrangement {
                case .columns:
                    columns(sides: .init(viewport: proxy.size, safeArea: safeArea), height: proxy.size.height)
                        .transition(.opacity)
                case .page:
                    page(sizes: .init(viewport: proxy.size)).transition(.opacity)
                }
            }
            .animation(Motion.change, value: arrangement)
        }
    }

    /// Everything below each other.
    private func page(sizes: LessonPageSizes) -> some View {
        LessonColumn(sizes: sizes, buttonTitle: buttonTitle, onMain: onMain) {
            LessonBoard(content: line.board)
                .clipShape(.rect(cornerRadius: sizes.fillsWidth ? 0 : Radius.board))
                .frame(width: sizes.board, height: sizes.board)
                .padding(.top, sizes.fillsWidth ? 0 : Spacing.medium)
            LessonSteps(line: line, onStep: onStep)
                .padding(.top, Spacing.medium)
                .padding(.horizontal, sizes.isPhone ? Spacing.medium : 0)
            paragraphs
                .padding(.horizontal, sizes.margin)
        }
    }

    /// The board on one side, and everything else on the other.
    private func columns(sides: PracticeLayout.Sides, height: CGFloat) -> some View {
        // The line and its note stay in view where there is enough height for that.
        let keepsSteps = sides.isRoomy && !dynamicTypeSize.isAccessibilitySize
        let top = sides.lessonTop
        return HStack(alignment: .top, spacing: sides.margin) {
            LessonBoard(content: line.board)
                .clipShape(.rect(cornerRadius: Radius.board))
                .frame(width: sides.board, height: sides.board)
                .padding(.top, top)
            VStack(spacing: 0) {
                if keepsSteps { LessonSteps(line: line, onStep: onStep).padding(.top, top) }
                ScrollView {
                    VStack(spacing: 0) {
                        if !keepsSteps { LessonSteps(line: line, onStep: onStep).padding(.top, top) }
                        paragraphs.padding(.top, keepsSteps ? Spacing.small : 0)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    LessonMainButton(title: buttonTitle, action: onMain)
                        .padding(.bottom, sides.lessonBottom(in: height))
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

    private var paragraphs: some View {
        VStack(alignment: .leading, spacing: Spacing.large) { text }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.tight)
            .padding(.bottom, Spacing.small)
    }
}

/// One column that is narrow enough to read, above a button that stays in view.
struct LessonColumn<Content: View>: View {
    let sizes: LessonPageSizes
    let buttonTitle: String
    let onMain: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 0) { content }
                .frame(width: sizes.width)
                .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LessonMainButton(title: buttonTitle, action: onMain)
                .padding(.bottom, Spacing.small)
                .frame(width: sizes.width - 2 * sizes.margin)
                .modifier(FadesWhatIsBehind())
        }
    }
}

/// The board of the line, only to look at.
private struct LessonBoard: View {
    let content: BoardContent

    var body: some View {
        BoardView(content: content) { _ in }
            // A finger on it scrolls the page.
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(LessonPresentation.spoken(content))
            .accessibilityAddTraits(.isImage)
    }
}

/// Steps through the line, with a note on the shown position.
private struct LessonSteps: View {
    let line: LessonLineState
    let onStep: (MoveStep) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            MoveStrip(
                moves: line.strip, currentMove: line.currentMove, canStepBack: line.canStepBack,
                canStepForward: line.canStepForward, onStep: onStep
            )
            ZStack {
                // There is always room for the longest note, so nothing below moves.
                ForEach(Array(line.notes.enumerated()), id: \.offset) { text($1).hidden() }
                text(line.note)
                    .contentTransition(.opacity)
                    .accessibilityLabel(line.note.spoken)
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: 72)
            .animation(Motion.change, value: line.note)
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

private struct LessonMainButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        MainActionButton(title: title, action: action)
            // Bars stop growing here, as the system's do. Holding a button shows it large.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .animation(Motion.change, value: title)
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
