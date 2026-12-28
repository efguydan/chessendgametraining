import SwiftUI
import UIKit

/// Whether the player is on the screen, or on the way to another one.
enum Presence {
    case here
    /// Swiping back, which they can still think better of.
    case swiping
    case leaving
}

/// Tells at the start of the way out. `onDisappear` comes at its end.
struct PresenceWatcher: UIViewControllerRepresentable {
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
