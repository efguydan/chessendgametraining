import SwiftUI

/// The page "How to approach it" as a function of its state.
struct ApproachContentView: View {
    let state: ApproachScreenState
    let onAction: (ApproachAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            if let text = state.text {
                LessonPage(
                    line: text.line, buttonTitle: ApproachPresentation.title(of: state.main),
                    onStep: { onAction(.step($0)) }, onMain: { onAction(.main) }
                ) {
                    StrongStart(start: text.goalStart, rest: text.goal).lineSpacing(4).foregroundStyle(palette.ink)
                    ApproachSteps(steps: text.steps, onAction: onAction)
                    MistakeCard(mistake: text.mistake)
                    AINote(words: text.aiNote)
                    // Apart from the text, like the positions of a lesson.
                    classicLessons.padding(.top, Spacing.medium)
                }
            } else {
                GeometryReader { proxy in
                    let sizes = LessonPageSizes(viewport: proxy.size)
                    LessonColumn(
                        sizes: sizes, buttonTitle: ApproachPresentation.title(of: state.main),
                        onMain: { onAction(.main) }
                    ) {
                        classicLessons
                            .padding(.horizontal, sizes.margin)
                            .padding(.top, Spacing.large)
                            .padding(.bottom, Spacing.small)
                    }
                }
            }
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(state.title, subtitle: ApproachPresentation.title)
    }

    @ViewBuilder private var classicLessons: some View {
        if let classic = state.classicLessons {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                SectionTitle(classic.title)
                if let note = classic.note {
                    Text(note).textStyle(.body).lineSpacing(4).foregroundStyle(palette.ink)
                }
                RowGroup { LessonRows(lessons: classic.lessons) { onAction(.openLesson($0)) } }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The plan, or the questions of a checklist with their lessons.
private struct ApproachSteps: View {
    let steps: [ApproachStepSummary]
    let onAction: (ApproachAction) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Every number takes the same width, because the first one is narrow.
    @ScaledMetric(relativeTo: .body) private var numberWidth = 12.0

    var body: some View {
        VStack(alignment: .leading, spacing: steps.contains { $0.question != nil } ? 18 : Spacing.medium) {
            ForEach(steps) { step in
                VStack(alignment: .leading, spacing: 10) {
                    text(of: step)
                    if !step.lessons.isEmpty {
                        LessonsToOpen(lessons: step.lessons, isOpen: step.isOpen) {
                            withAnimation(reduceMotion ? nil : Motion.expand) { onAction(.toggle(step.id)) }
                        } onOpenLesson: { onAction(.openLesson($0)) }
                    }
                }
                // Moves as one when a row above opens.
                .geometryGroup()
            }
        }
    }

    private func text(of step: ApproachStepSummary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
            Text("\(step.id + 1)")
                .textStyle(.strongBody)
                .foregroundStyle(palette.solved)
                .frame(minWidth: numberWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                if let question = step.question { Text(question).textStyle(.cardTitle) }
                Text(step.text).textStyle(.body).lineSpacing(4)
            }
            .foregroundStyle(palette.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ApproachPresentation.spoken(step))
    }
}

/// The classic lessons that answer a question, behind a row that opens in place.
private struct LessonsToOpen: View {
    let lessons: [LessonSummary]
    let isOpen: Bool
    let onToggle: () -> Void
    let onOpenLesson: (LessonSummary.ID) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        let title = ApproachPresentation.title(of: lessons), names = ApproachPresentation.names(of: lessons)
        VStack(spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: Spacing.medium) {
                    RowText(title: title, detail: isOpen ? nil : names)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .frame(width: 20)
                        .foregroundStyle(palette.inkSecondary)
                }
                .padding(.leading, RowMetrics.margin)
                .padding(.trailing, Spacing.medium)
                .padding(.vertical, Spacing.small)
                .frame(minHeight: 60)
                .contentShape(.rect)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("\(title), \(names)")
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            if isOpen {
                VStack(spacing: 0) {
                    RowDivider()
                    LessonRows(lessons: lessons, onOpen: onOpenLesson)
                }
                .transition(.opening)
            }
        }
        .background(palette.card)
        .clipShape(.rect(cornerRadius: Radius.group))
    }
}
