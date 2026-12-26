import SwiftUI
import UIKit

extension View {
    /// Keeps the screen on while the player thinks. Ten minutes after the last touch or change of `activity`, the
    /// device locks as usual.
    func keepsScreenOn(whileChanging activity: some Equatable) -> some View {
        modifier(KeepsScreenOn(activity: activity))
    }
}

private struct KeepsScreenOn<Activity: Equatable>: ViewModifier {
    let activity: Activity

    @State private var screen = ScreenAwake()
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .background { TouchWatcher(onTouch: screen.stayOn).accessibilityHidden(true) }
            .onChange(of: activity) { screen.stayOn() }
            .onChange(of: scenePhase) { _, phase in
                // The player came back to the app.
                if phase == .active { screen.stayOn() }
            }
            .onAppear(perform: screen.stayOn)
            .onDisappear(perform: screen.letLock)
    }
}

/// Stops the device from locking for a limited time.
final class ScreenAwake {
    private let limit: Duration
    private let keepOn: (Bool) -> Void
    private var timer: Task<Void, Never>?

    init(
        limit: Duration = .seconds(600),
        keepOn: @escaping (Bool) -> Void = { UIApplication.shared.isIdleTimerDisabled = $0 }
    ) {
        self.limit = limit
        self.keepOn = keepOn
    }

    /// Starts the time again.
    func stayOn() {
        keepOn(true)
        timer?.cancel()
        timer = Task { [limit, keepOn] in
            try? await Task.sleep(for: limit)
            if !Task.isCancelled { keepOn(false) }
        }
    }

    func letLock() {
        timer?.cancel()
        keepOn(false)
    }
}

/// Notices every touch in the window, and leaves it to whatever it was meant for.
private struct TouchWatcher: UIViewRepresentable {
    let onTouch: () -> Void

    func makeUIView(context: Context) -> Watcher { Watcher(onTouch: onTouch) }

    func updateUIView(_ view: Watcher, context: Context) {}

    final class Watcher: UIView {
        private let recognizer: Recognizer

        init(onTouch: @escaping () -> Void) {
            recognizer = Recognizer(onTouch: onTouch)
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }
    }

    final class Recognizer: UIGestureRecognizer {
        private let onTouch: () -> Void

        init(onTouch: @escaping () -> Void) {
            self.onTouch = onTouch
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            onTouch()
            state = .failed
        }
    }
}
