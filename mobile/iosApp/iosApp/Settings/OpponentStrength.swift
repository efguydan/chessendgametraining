@preconcurrency import EndgameCore

/// How hard the opponent thinks when Stockfish picks its moves.
enum OpponentStrength: CaseIterable {
    case quick, strong, deepest

    /// The strength whose time comes closest, whatever was saved before.
    init(_ settings: PracticeSettings) {
        self = Self.allCases.min {
            abs($0.seconds - settings.searchSeconds) < abs($1.seconds - settings.searchSeconds)
        } ?? .strong
    }

    /// The search ends at this depth or when the time is up, whichever comes first.
    var depth: Int32 {
        switch self {
        case .quick: 12
        case .strong: 20
        case .deepest: 36
        }
    }

    var seconds: Int32 {
        switch self {
        case .quick: 1
        case .strong: 10
        case .deepest: 30
        }
    }

    var name: String {
        switch self {
        case .quick: "Quick"
        case .strong: "Strong"
        case .deepest: "Deepest"
        }
    }

    var meaning: String { "Thinks for up to \(seconds) \(seconds == 1 ? "second" : "seconds")" }
}
