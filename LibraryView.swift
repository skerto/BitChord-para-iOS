import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        List {
            if !library.favorites.isEmpty {
                Section("Favoritos") {
                    ForEach(library.favorites) { track in
                        TrackRow(track: track, list: library.favorites)
                    }
                }
            }
            if !library.recents.isEmpty {
                Section("Tocadas recentemente") {
                    ForEach(library.recents) { track in
                        TrackRow(track: track, list: library.recents)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if library.favorites.isEmpty && library.recents.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "heart").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Seus favoritos e o histórico aparecem aqui")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }
        }
        .navigationTitle("Biblioteca")
    }
}
