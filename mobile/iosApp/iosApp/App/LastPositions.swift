@preconcurrency import EndgameCore
import Foundation

/// The position the player opened last in each category, so they can carry on where they were.
/// Kept in a file on this device, apart from their progress.
final class LastPositions {
    /// Has the FEN too, because upstream may move a position to another place in the catalogue.
    private struct Entry: Codable {
        let category: Int32
        let subcategory: Int32
        let index: Int32
        let fen: String
    }

    private let catalog: PositionCatalog
    private let file: URL
    /// Newest first, with at most one for each category.
    private var opened: [PositionId]

    init(catalog: PositionCatalog, directory: URL) {
        self.catalog = catalog
        file = directory.appending(path: "last-positions.json")
        let entries = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))) ?? []
        opened = entries.compactMap { Self.find($0, in: catalog) }
    }

    /// `nil` before the player has opened anything.
    var latest: PositionId? { opened.first }

    func latest(in category: Int) -> PositionId? { opened.first { $0.category == Int32(category) } }

    func record(_ id: PositionId) {
        guard id != latest else { return }
        opened.removeAll { $0.category == id.category }
        opened.insert(id, at: 0)
        save()
    }

    /// If the device refuses the write, for example because it is full, the next position saves again.
    private func save() {
        let entries = opened.map {
            Entry(category: $0.category, subcategory: $0.subcategory, index: $0.index, fen: catalog.position(at: $0).fen)
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }

    private static func find(_ entry: Entry, in catalog: PositionCatalog) -> PositionId? {
        if let subcategory = catalog.categories[safe: Int(entry.category)]?.subcategories[safe: Int(entry.subcategory)],
           subcategory.games[safe: Int(entry.index)]?.fen == entry.fen {
            return PositionId(category: entry.category, subcategory: entry.subcategory, index: entry.index)
        }
        for (category, group) in catalog.categories.enumerated() {
            for (subcategory, games) in group.subcategories.map(\.games).enumerated() {
                guard let index = games.firstIndex(where: { $0.fen == entry.fen }) else { continue }
                return PositionId(category: Int32(category), subcategory: Int32(subcategory), index: Int32(index))
            }
        }
        return nil
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
