import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case listenNow, search, library
    var id: String { rawValue }

    var title: String {
        switch self {
        case .listenNow: return "Ouvir Agora"
        case .search: return "Buscar"
        case .library: return "Biblioteca"
        }
    }

    var icon: String {
        switch self {
        case .listenNow: return "play.circle.fill"
        case .search: return "magnifyingglass"
        case .library: return "music.note.list"
        }
    }
}

struct RootView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @EnvironmentObject private var network: NetworkMonitor
    @EnvironmentObject private var updates: UpdateChecker
    @State private var selection: AppSection? = .listenNow
    @State private var showNowPlaying = false

    var body: some View {
        Group {
            if hSize == .regular { splitLayout } else { tabLayout }
        }
        .sheet(isPresented: $showNowPlaying) { NowPlayingView() }
        .overlay(alignment: .top) {
            if !network.isConnected {
                Label("Sem conexão", systemImage: "wifi.slash")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: network.isConnected)
        .alert(item: $updates.available) { release in
            Alert(
                title: Text("Nova versão \(release.version)"),
                message: Text("Há uma atualização do BitChord disponível."),
                primaryButton: .default(Text("Atualizar")) {
                    if let url = release.url { UIApplication.shared.open(url) }
                },
                secondaryButton: .cancel(Text("Depois"))
            )
        }
    }

    // iPhone (e iPad em Split View estreito): barra de abas.
    private var tabLayout: some View {
        TabView(selection: Binding(get: { selection ?? .listenNow }, set: { selection = $0 })) {
            ForEach(AppSection.allCases) { section in
                content(for: section)
                    .tabItem { Label(section.title, systemImage: section.icon) }
                    .tag(section)
            }
        }
    }

    // iPad em tela cheia: barra lateral, como no Apple Music.
    private var splitLayout: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.icon).tag(section)
            }
            .navigationTitle("BitChord")
        } detail: {
            content(for: selection ?? .listenNow)
        }
    }

    @ViewBuilder
    private func content(for section: AppSection) -> some View {
        NavigationStack {
            switch section {
            case .listenNow: HomeView()
            case .search: SearchView()
            case .library: LibraryView()
            }
        }
        .miniPlayerInset { showNowPlaying = true }
    }
}
