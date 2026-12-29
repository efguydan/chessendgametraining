import SwiftUI
import UIKit

extension View {
    /// Settles between swiping back and dragging a piece: a touch that starts on a piece drags it. Anywhere else the
    /// swipe works from the edge of the screen, but not from the middle, where players try to drag things.
    ///
    /// - Parameter isPiece: Whether a point of this view has a piece that can be moved now.
    func pieceDragsWinOverSwipingBack(isPiece: @escaping (CGPoint, CGSize) -> Bool) -> some View {
        background { SwipeBackRules(isPiece: isPiece).accessibilityHidden(true) }
    }
}

private struct SwipeBackRules: UIViewControllerRepresentable {
    let isPiece: (CGPoint, CGSize) -> Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) { controller.isPiece = isPiece }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var isPiece: (CGPoint, CGSize) -> Bool = { _, _ in false }
        private lazy var pieceTouch = PieceTouchRecognizer { [weak self] touch in
            guard let self else { return false }
            return isPiece(touch.location(in: view), view.bounds.size)
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            pieceTouch.delegate = self
            // Not on this view, which is behind the board and gets no touches.
            navigationController?.view.addGestureRecognizer(pieceTouch)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            // Not earlier: a swipe from the middle may be what brings this screen back. Turned off halfway, it would
            // never end.
            setSwipesFromTheMiddle(false)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            pieceTouch.view?.removeGestureRecognizer(pieceTouch)
            // A swipe that is cancelled makes the screen appear again, which turns this off again.
            setSwipesFromTheMiddle(true)
        }

        private func setSwipesFromTheMiddle(_ isEnabled: Bool) {
            if #available(iOS 26, *) {
                navigationController?.interactiveContentPopGestureRecognizer?.isEnabled = isEnabled
            }
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool { isSwipeBack(other) }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { !isSwipeBack(other) }

        private func isSwipeBack(_ recognizer: UIGestureRecognizer) -> Bool {
            recognizer === navigationController?.interactivePopGestureRecognizer
        }
    }
}

/// Recognises a touch that starts on a piece, at once, and fails at once anywhere else.
private final class PieceTouchRecognizer: UIGestureRecognizer {
    private let isPiece: (UITouch) -> Bool

    init(isPiece: @escaping (UITouch) -> Bool) {
        self.isPiece = isPiece
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard state == .possible, let touch = touches.first else { return }
        state = isPiece(touch) ? .began : .failed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .began || state == .changed { state = .ended }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .began || state == .changed { state = .cancelled }
    }
}
