import SwiftUI

struct SearchView: View {
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.secondary)
            }
            ForEach(results) { track in
                TrackRow(track: track, list: results)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .overlay {
            if loading && results.isEmpty {
                ProgressView()
            } else if query.isEmpty && results.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Busque músicas, artistas e álbuns").foregroundStyle(.secondary)
                }
            } else if !loading && results.isEmpty && errorMessage == nil {
                Text("Nenhum resultado").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Buscar")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "YouTube Music")
        .task(id: query) { await runSearch() }
    }

    private func runSearch() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { results = []; errorMessage = nil; return }
        // Debounce: se o texto mudar em 350 ms, esta tarefa é cancelada.
        try? await Task.sleep(nanoseconds: 350_000_000)
        if Task.isCancelled { return }
        loading = true
        errorMessage = nil
        do {
            let found = try await YouTubeClient.shared.search(q)
            if Task.isCancelled { return }
            results = found
        } catch {
            if Task.isCancelled { return }
            results = []
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}
