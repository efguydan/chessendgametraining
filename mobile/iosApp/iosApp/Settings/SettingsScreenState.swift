@preconcurrency import EndgameCore

/// Everything the settings screen draws, apart from tips.
struct SettingsScreenState: Equatable {
    var appearance: AppearanceSettings
    var practice: PracticeSettings
    var playsSounds: Bool
    var playsHaptics: Bool
    var syncsProgress: Bool
    /// Whether the player is signed in to iCloud on this device.
    var isCloudAvailable: Bool
    var solvedCount: Int

    var strength: OpponentStrength { OpponentStrength(practice) }

    var syncDetail: String {
        isCloudAvailable
            ? "Progress on all your Apple devices"
            : "iCloud is off on this device, so progress stays here"
    }

    var progressDetail: String {
        switch solvedCount {
        case 0: "No positions solved yet"
        case 1: "1 position solved"
        default: "\(solvedCount.formatted()) positions solved"
        }
    }

    /// What a reset does. A later sync carries it over, because the shared code lets the newest reset win.
    var resetWarning: String {
        let warning = syncsProgress
            ? "This clears your results on this device and on all your devices that sync with iCloud."
            : "This clears your results on this device. If you turn on iCloud sync later, it clears them on your "
                + "other devices too."
        return warning + " You cannot undo it."
    }
}

enum SettingsAction {
    case theme(AppTheme)
    case mode(AppearanceMode)
    case pieces(PieceStyle)

    case strength(OpponentStrength)
    case premoves(Bool)
    case tablebase(Bool)
    case movesToMate(Bool)
    case easyWins(TrivialPositions)
    case repetition(Bool)

    case sounds(Bool)
    case haptics(Bool)

    case sync(Bool)
    case resetProgress
}

extension AppTheme {
    var name: String {
        switch self {
        case .slate: "Slate"
        case .green: "Green"
        case .plum: "Plum"
        case .terracotta: "Terracotta"
        }
    }
}

extension AppearanceMode {
    var name: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

extension PieceStyle {
    var name: String {
        switch self {
        case .soft: "Soft"
        case .classic: "Classic"
        }
    }
}

extension TrivialPositions {
    var name: String {
        switch self {
        case .ask: "Ask me"
        case .solve: "Finish it"
        case .playOn: "Play on"
        }
    }
}
