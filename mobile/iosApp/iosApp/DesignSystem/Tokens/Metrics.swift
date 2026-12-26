import CoreGraphics

nonisolated enum Spacing {
    static let tight: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let extraLarge: CGFloat = 24
}

nonisolated enum Radius {
    static let button: CGFloat = 16
    static let card: CGFloat = 16
    static let largeCard: CGFloat = 20
    /// Rows that belong together.
    static let group: CGFloat = 18
    /// A number to tap.
    static let number: CGFloat = 14
    static let tile: CGFloat = 12
    static let move: CGFloat = 10
    /// Small, because the coordinates sit in the corners.
    static let board: CGFloat = 6
    /// A small board without coordinates.
    static let thumbnail: CGFloat = 10
    static let sheet: CGFloat = 38
}

nonisolated enum ControlSize {
    /// The smallest side of anything that can be tapped.
    static let touch: CGFloat = 44
    static let tool: CGFloat = 60
    static let mainAction: CGFloat = 58
    static let secondaryAction: CGFloat = 50
    /// The main action of a card among other cards.
    static let cardAction: CGFloat = 46
}
