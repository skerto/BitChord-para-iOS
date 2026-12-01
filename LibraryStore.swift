import Foundation

/// Favoritos e histórico, salvos em JSON na pasta Documents.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [Track] = []
    @Published private(set) var recents: [Track] = []

    private struct Snapshot: Codable {
        var favorites: [Track]
        var recents: [Track]
    }

    private let fileURL: URL = {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("library.json")
    }()

    init() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        favorites = snap.favorites
        recents = snap.recents
    }

    func isFavorite(_ track: Track) -> Bool {
        favorites.contains { $0.id == track.id }
    }

    func toggleFavorite(_ track: Track) {
        if let i = favorites.firstIndex(where: { $0.id == track.id }) {
            favorites.remove(at: i)
        } else {
            favorites.insert(track, at: 0)
        }
        save()
    }

    func addRecent(_ track: Track) {
        recents.removeAll { $0.id == track.id }
        recents.insert(track, at: 0)
        if recents.count > 50 { recents.removeLast(recents.count - 50) }
        save()
    }

    private func save() {
        let snap = Snapshot(favorites: favorites, recents: recents)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
