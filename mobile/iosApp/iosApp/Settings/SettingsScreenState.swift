@preconcurrency import EndgameCore

/// Everything the settings screen draws.
struct SettingsScreenState: Equatable {
    var appearance: AppearanceSettings
    var practice: PracticeSettings
    var playsSounds: Bool
    var soundSet: SoundSet
    var playsHaptics: Bool
    var syncsProgress: Bool
    /// Whether iCloud Drive is on for this device. Progress syncs through another part of iCloud, which cannot be asked
    /// and may work without it.
    var isCloudAvailable: Bool
    var solvedCount: Int

    var strength: OpponentStrength { OpponentStrength(practice) }

    var syncDetail: String {
        isCloudAvailable
            ? "Progress on all your Apple devices"
            : "Needs iCloud to be on for this device"
    }

    var progressDetail: String {
        switch solvedCount {
        case 0: "No positions solved yet"
        case 1: "1 position solved"
        default: "\(solvedCount.formatted()) positions solved"
        }
    }

    /// What a reset does. With sync off, the shared code keeps it to this device.
    var resetWarning: String {
        let warning = syncsProgress
            ? "This clears your results on this device and on all your devices that sync with iCloud."
            : "This clears your results on this device. If you turn on iCloud sync later, the results in iCloud come "
                + "back."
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
    case soundSet(SoundSet)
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

extension SoundSet {
    var name: String {
        switch self {
        case .felt: "Felt"
        case .wood: "Wood"
        case .marimba: "Marimba"
        case .plain: "Plain"
        }
    }

    var meaning: String {
        switch self {
        case .felt: "Soft taps, gentle chimes"
        case .wood: "Pieces on a wooden board"
        case .marimba: "Warm, round notes"
        case .plain: "Short and simple"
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
