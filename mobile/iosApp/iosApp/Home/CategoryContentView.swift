@preconcurrency import EndgameCore
import SwiftUI

/// A category's screen as a function of its state.
struct CategoryContentView: View {
    let state: CategoryScreenState
    let onAction: (CategoryAction) -> Void
    let onOpen: (PositionCell.ID) -> Void
    let onOpenApproach: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width >= 700 && !dynamicTypeSize.isAccessibilitySize
            ZStack {
                if isWide {
                    SubcategoryColumns(
                        state: state, listWidth: min(380, proxy.size.width * 0.4), onAction: onAction, onOpen: onOpen,
                        onOpenApproach: onOpenApproach
                    )
                    .transition(.opacity)
                } else {
                    SubcategoryList(state: state, onAction: onAction, onOpen: onOpen, onOpenApproach: onOpenApproach)
                        .transition(.opacity)
                }
            }
            .animation(Motion.change, value: isWide)
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(state.title)
    }
}

private struct SectionStart: Hashable {
    let subcategory: Int
}

/// Subcategories that open in place, one at a time.
private struct SubcategoryList: View {
    let state: CategoryScreenState
    let onAction: (CategoryAction) -> Void
    let onOpen: (PositionCell.ID) -> Void
    let onOpenApproach: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(state.subcategories) { subcategory in
                        section(subcategory) { toggle(subcategory, scroll) }
                    }
                }
                .padding(.horizontal, Spacing.large)
                .padding(.top, Spacing.medium)
                .padding(.bottom, Spacing.extraLarge)
            }
            .modifier(FollowsLastOpened(state: state, scroll: scroll))
        }
    }

    private func section(_ subcategory: SubcategorySummary, onToggle: @escaping () -> Void) -> some View {
        let isOpen = state.isOpen && state.chosen == subcategory.id
        return VStack(spacing: 0) {
            SubcategoryRow(subcategory: subcategory, action: onToggle)
                .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
                // Moves as one when others open and close. Otherwise the count fades to its new place by itself.
                .geometryGroup()
            if isOpen {
                VStack(spacing: Spacing.small) {
                    if let approach = state.approach { ApproachRow(approach: approach, action: onOpenApproach) }
                    PositionGrid(cells: state.cells, onOpen: onOpen)
                }
                .padding(.top, Spacing.tight)
                .padding(.horizontal, Spacing.medium)
                .padding(.bottom, 14)
                .transition(.opening)
            }
        }
        .background(palette.card.opacity(isOpen ? 1 : 0))
        .clipShape(.rect(cornerRadius: Radius.card))
        .background(alignment: .top) {
            // Where to scroll to: a little above, clear of the fade under the header.
            Color.clear
                .frame(height: 1)
                .alignmentGuide(.top) { _ in Spacing.large }
                .id(SectionStart(subcategory: subcategory.id))
        }
    }

    private func toggle(_ subcategory: SubcategorySummary, _ scroll: ScrollViewProxy) {
        // Closing a long grid above would carry the row out of sight.
        let closesAbove = state.isOpen && state.chosen < subcategory.id
        withAnimation(reduceMotion ? nil : Motion.expand) {
            onAction(.toggle(subcategory.id))
            if closesAbove { scroll.scrollTo(SectionStart(subcategory: subcategory.id), anchor: .top) }
        }
    }
}

/// The list on one side, and the positions of the chosen subcategory on the other.
private struct SubcategoryColumns: View {
    let state: CategoryScreenState
    let listWidth: CGFloat
    let onAction: (CategoryAction) -> Void
    let onOpen: (PositionCell.ID) -> Void
    let onOpenApproach: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.large) {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(state.subcategories) { subcategory in
                            let isChosen = state.chosen == subcategory.id
                            SubcategoryRow(subcategory: subcategory) { onAction(.choose(subcategory.id)) }
                                .background(
                                    palette.card.opacity(isChosen ? 1 : 0), in: .rect(cornerRadius: Radius.card)
                                )
                                .accessibilityAddTraits(isChosen ? .isSelected : [])
                                .id(subcategory.id)
                        }
                    }
                    .animation(Motion.change, value: state.chosen)
                    .padding(.vertical, Spacing.medium)
                }
                .modifier(ScrollsOnceLaidOut { scroll.scrollTo(state.chosen, anchor: .center) })
            }
            .frame(width: listWidth)
            ZStack {
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(spacing: Spacing.small) {
                            if let approach = state.approach { ApproachRow(approach: approach, action: onOpenApproach) }
                            PositionGrid(cells: state.cells, cellSize: 58, onOpen: onOpen)
                        }
                        .padding(Spacing.large)
                        .background(palette.card, in: .rect(cornerRadius: Radius.largeCard))
                        .padding(.vertical, Spacing.medium)
                    }
                    .modifier(FollowsLastOpened(state: state, scroll: scroll))
                }
                // Each subcategory starts at its own top.
                .id(state.chosen)
                .transition(.opacity)
            }
            .animation(Motion.change, value: state.chosen)
        }
        .padding(.horizontal, Spacing.extraLarge)
    }
}

/// Brings the position the player opened last into sight, when the screen opens and when they come back from another.
/// Without one, it starts at the open subcategory.
private struct FollowsLastOpened: ViewModifier {
    let state: CategoryScreenState
    let scroll: ScrollViewProxy

    func body(content: Content) -> some View {
        content
            .modifier(ScrollsOnceLaidOut {
                follow(anchor: .center)
                if state.lastOpened == nil {
                    scroll.scrollTo(SectionStart(subcategory: state.chosen), anchor: .top)
                }
            })
            .onChange(of: state.lastOpened) { old, new in
                // In the same grid, stay where they were if the position is in sight.
                follow(anchor: old?.subcategory == new?.subcategory ? nil : .center)
            }
    }

    private func follow(anchor: UnitPoint?) {
        guard let last = state.lastOpened else { return }
        // The grid may have just changed, and iOS 26 does not find positions in it before it is laid out.
        Task { scroll.scrollTo(last, anchor: anchor) }
    }
}

/// Scrolls to where the screen should start. Doing it when the view appears is too early on iOS 26.
private struct ScrollsOnceLaidOut: ViewModifier {
    let scroll: () -> Void

    func body(content: Content) -> some View {
        content.onGeometryChange(for: Bool.self, of: { $0.size.height > 0 }) { hasSize in
            if hasSize { Task { scroll() } }
        }
    }
}

/// Leads to what the app says about the positions below it.
private struct ApproachRow: View {
    let approach: ApproachRowSummary
    let action: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        LinkRow(title: ApproachPresentation.title, detail: approach.detail, action: action)
            .background(palette.inset, in: .rect(cornerRadius: Radius.tile))
            .accessibilityLabel(ApproachPresentation.spoken(approach))
            // Voice Control listens for the words that show.
            .accessibilityInputLabels([ApproachPresentation.title])
    }
}

/// A subcategory with its progress.
private struct SubcategoryRow: View {
    let subcategory: SubcategorySummary
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                ProgressRing(fraction: subcategory.fraction)
                layout {
                    Text(subcategory.name)
                        .textStyle(.rowTitle)
                        .foregroundStyle(palette.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(subcategory.solved) of \(subcategory.total)")
                        .textStyle(.detail)
                        .foregroundStyle(palette.inkSecondary)
                        .contentTransition(.opacity)
                        .animation(Motion.progress, value: subcategory.solved)
                }
                .multilineTextAlignment(.leading)
            }
            .padding(.leading, Spacing.medium)
            .padding(.trailing, 14)
            .padding(.vertical, 7)
            .frame(minHeight: 54)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(BrowsePresentation.spoken(subcategory))
    }
}
