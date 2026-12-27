import SwiftUI

/// The app's animations. Add a token here before using a new curve.
nonisolated enum Motion {
    /// A piece going to its square. Shorter than the shared store's pause between moves, so each move lands first.
    static let move: Animation = .spring(duration: 0.28, bounce: 0)
    /// A captured piece disappearing as the other one arrives.
    static let capture: Animation = .easeOut(duration: 0.12).delay(0.08)
    /// Text, colours and marks changing with the state.
    static let change: Animation = .smooth(duration: 0.25)
    static let press: Animation = .easeOut(duration: 0.12)
    /// Bars and rings filling up. Slow enough to be seen while the player returns from a game. Stays on with
    /// Reduce Motion, because it informs.
    static let progress: Animation = .smooth(duration: 0.7).delay(0.15)
    /// A row opening to show what is in it.
    static let expand: Animation = .smooth(duration: 0.35)
    static let sheet: Animation = .spring(duration: 0.45, bounce: 0.12)
    /// One theme fading into another, in seconds, because UIKit does it for the whole window.
    static let theme: TimeInterval = 0.4

    /// Long enough to see the last move before the result covers part of the board.
    static let resultDelay: Duration = .milliseconds(700)
    /// How long a confirmation such as "Position copied" stays.
    static let messageTime: Duration = .seconds(2)
    /// How long a button that has just got another meaning ignores taps, so it does not get the second half of a double
    /// tap.
    static let buttonRest: Duration = .milliseconds(600)
}
