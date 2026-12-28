import SwiftUI
import UIKit

extension View {
    /// Tells the player how the game ended and what they can do next, in the system's sheet. The board stays where it
    /// is and in view.
    ///
    /// - Parameters:
    ///   - result: `nil` when there is none, or when it has a place of its own on the screen.
    ///   - position: Follows the sheet, for what is behind it.
    ///   - bottomInset: The safe area at the bottom of the screen.
    ///   - onAction: Runs when the player chooses something in the sheet.
    ///   - onClose: Runs when the player closes it.
    func resultSheet(
        _ result: PracticeResult?, position: ResultSheetPosition, hasNext: Bool, bottomInset: CGFloat,
        onAction: @escaping (PracticeAction) -> Void, onClose: @escaping () -> Void
    ) -> some View {
        modifier(ResultSheetPresenter(
            result: result, position: position, hasNext: hasNext, bottomInset: bottomInset, onAction: onAction,
            onClose: onClose
        ))
    }
}

/// Where the sheet is. It has one height, but it follows the finger that pulls it down.
@Observable
final class ResultSheetPosition {
    /// From when it starts to rise until it is certain that it goes.
    private(set) var isUp = false
    /// Its upper edge, from the top of the window.
    private var top = CGFloat.infinity

    /// Whether the sheet lies over a part of something that ends at `bottom`, from the top of the window.
    func covers(_ bottom: CGFloat) -> Bool { isUp && top < bottom }

    func rise() {
        // Not where the one before was last seen.
        top = .infinity
        isUp = true
    }

    /// The sheet moves on until it is gone, but nothing has to wait for that.
    func leave() { isUp = false }

    func move(to top: CGFloat) { self.top = top }
}

private struct ResultSheetPresenter: ViewModifier {
    let result: PracticeResult?
    let position: ResultSheetPosition
    let hasNext: Bool
    let bottomInset: CGFloat
    let onAction: (PracticeAction) -> Void
    let onClose: () -> Void

    /// The sheet stays the same one when its words change, as when progress arrives from iCloud.
    private struct Shown: Identifiable {
        let id = 0
        let result: PracticeResult
        let hasNext: Bool
    }

    @State private var shown: Shown?
    @State private var presence = Presence.here

    func body(content: Content) -> some View {
        // The sheet belongs to the whole window, so it would stay over the screen that comes next.
        let wanted = presence == .leaving ? nil : result
        content
            .background { PresenceWatcher(presence: $presence).accessibilityHidden(true) }
            .task(id: wanted) {
                guard let wanted else { return shown = nil }
                if shown == nil {
                    guard (try? await waitForItsTurn()) != nil else { return }
                }
                shown = Shown(result: wanted, hasNext: hasNext)
            }
            .onChange(of: shown != nil) { _, isShown in
                if isShown { position.rise() } else { position.leave() }
                // The player closed it. Everything else that closes it takes `wanted` away first.
                if !isShown, wanted != nil { onClose() }
            }
            .sheet(item: $shown) { shown in
                ResultSheet(
                    result: shown.result, hasNext: shown.hasNext, bottomInset: bottomInset, onAction: onAction
                )
                .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).minY }, action: position.move)
            }
    }

    /// The system shows one thing at a time. It forgets a sheet that comes during something else, such as the question
    /// before a restart.
    private func waitForItsTurn() async throws {
        while isBusy {
            while isBusy { try await Task.sleep(for: .milliseconds(100)) }
            // One thing can lead to the next, as the menu does to sharing.
            try await Task.sleep(for: .milliseconds(400))
        }
    }

    private var isBusy: Bool { presence == .swiping || UIApplication.shared.isPresenting }
}

private struct ResultSheet: View {
    let result: PracticeResult
    let hasNext: Bool
    let bottomInset: CGFloat
    let onAction: (PracticeAction) -> Void

    @State private var height: CGFloat = 0
    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        ScrollView {
            ResultContent(
                result: result, hasNext: hasNext, isBrief: true, isTitleFocused: $isTitleFocused, onAction: onAction
            )
            .padding(.bottom, bottomInset > 0 ? Spacing.small : 18)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        // Without this the system dims the board.
        .presentationBackgroundInteraction(.enabled)
        .modifier(SheetSurface())
        // Once the sheet has come up, because the system then moves the focus itself.
        .background { VoiceOverInSheet { isTitleFocused = true }.accessibilityHidden(true) }
    }
}

/// The system's sheet in the colours of the theme.
private struct SheetSurface: ViewModifier {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, *), !reduceTransparency {
            content.background { palette.sheetOverGlass.ignoresSafeArea() }
        } else {
            content.presentationBackground(palette.sheet)
        }
    }
}

/// Keeps VoiceOver in a sheet that leaves the screen behind it in use, where the system lets it out.
private struct VoiceOverInSheet: UIViewControllerRepresentable {
    let onShown: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller(onShown: onShown) }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private let onShown: () -> Void
        private weak var behind: UIView?

        init(onShown: @escaping () -> Void) {
            self.onShown = onShown
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            behind = presentingViewController?.view
            behind?.accessibilityElementsHidden = true
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            onShown()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            behind?.accessibilityElementsHidden = false
        }
    }
}

/// Whether the player is on the screen, or on the way back from it.
private enum Presence {
    case here
    /// Swiping back, which they can still think better of.
    case swiping
    case leaving
}

private struct PresenceWatcher: UIViewControllerRepresentable {
    @Binding var presence: Presence

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onChange = { if presence != $0 { presence = $0 } }
    }

    final class Controller: UIViewController {
        var onChange: (Presence) -> Void = { _ in }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            onChange(.here)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let transition = transitionCoordinator, transition.isInteractive else { return onChange(.leaving) }
            onChange(.swiping)
            transition.notifyWhenInteractionChanges { [weak self] in
                self?.onChange($0.isCancelled ? .here : .leaving)
            }
        }
    }
}
