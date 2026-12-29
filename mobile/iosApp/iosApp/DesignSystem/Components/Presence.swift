import SwiftUI
import UIKit

/// Whether the player is on the screen, or on the way to another one.
enum Presence {
    case here
    /// Swiping back, which they can still think better of.
    case swiping
    /// On the way out, or away.
    case leaving
}

extension View {
    /// Tells when another screen covers this one: at the start of the way there, and once this one is back.
    func onCover(perform tell: @escaping (_ isCovered: Bool) -> Void) -> some View {
        modifier(CoverWatcher(tell: tell))
    }
}

private struct CoverWatcher: ViewModifier {
    let tell: (Bool) -> Void
    @State private var presence = Presence.here

    func body(content: Content) -> some View {
        content
            .background { PresenceWatcher(presence: $presence).accessibilityHidden(true) }
            .onChange(of: presence == .leaving) { tell($1) }
    }
}

/// Tells at the start of the way out, where `onDisappear` comes at its end. And at the end of the way back, where
/// `onAppear` comes at its start, also when the player only pulls the screen above aside to look.
struct PresenceWatcher: UIViewControllerRepresentable {
    @Binding var presence: Presence

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onChange = { if presence != $0 { presence = $0 } }
    }

    final class Controller: UIViewController {
        var onChange: (Presence) -> Void = { _ in }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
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
