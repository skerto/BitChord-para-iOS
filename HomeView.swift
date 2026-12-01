import SwiftUI

struct HomeView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var network: NetworkMonitor

    @State private var shelves: [Shelf] = []
    @State private var loading = false
    @State private var failed = false

    private let seeds = ["Hits do Brasil", "Pop internacional", "Sertanejo", "Rock clássico", "Lo-fi para relaxar"]

    private var cardSize: CGFloat { hSize == .regular ? 180 : 150 }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if !library.recents.isEmpty {
                    shelf(title: "Tocadas recentemente", tracks: Array(library.recents.prefix(15)))
                }
                ForEach(shelves) { shelf(title: $0.title, tracks: $0.tracks) }

                if loading && shelves.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                }
                if failed && shelves.isEmpty {
                    VStack(spacing: 12) {
                        Text("Não foi possível carregar as sugestões.").foregroundStyle(.secondary)
                        Button("Tentar de novo") { Task { await load() } }.buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity).padding(.top, 60)
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Ouvir Agora")
        .task { if shelves.isEmpty { await load() } }
        .refreshable { await load() }
        .onChange(of: network.isConnected) { connected in
            if connected && shelves.isEmpty { Task { await load() } }
        }
    }

    private func shelf(title: String, tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold()).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(tracks) { track in
                        Button { player.play(track, in: tracks) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkView(url: track.thumbnailURL, size: cardSize, corner: 10)
                                Text(track.title).font(.subheadline.weight(.medium)).lineLimit(1)
                                Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(width: cardSize, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func load() async {
        loading = true
        failed = false
        var results: [Int: Shelf] = [:]
        await withTaskGroup(of: (Int, Shelf?).self) { group in
            for (i, seed) in seeds.enumerated() {
                group.addTask {
                    guard let tracks = try? await YouTubeClient.shared.search(seed), !tracks.isEmpty else {
                        return (i, nil)
                    }
                    return (i, Shelf(title: seed, tracks: Array(tracks.prefix(15))))
                }
            }
            for await (i, shelf) in group { if let shelf { results[i] = shelf } }
        }
        shelves = results.keys.sorted().compactMap { results[$0] }
        failed = shelves.isEmpty
        loading = false
    }
}
