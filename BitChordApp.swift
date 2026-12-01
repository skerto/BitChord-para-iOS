import SwiftUI

@main
struct BitChordApp: App {
    @StateObject private var network = NetworkMonitor()
    @StateObject private var player = PlayerManager()
    @StateObject private var library = LibraryStore()
    @StateObject private var updates = UpdateChecker()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(network)
                .environmentObject(player)
                .environmentObject(library)
                .environmentObject(updates)
                .tint(Theme.accent)
                .task {
                    player.network = network
                    player.onTrackStarted = { [library] track in library.addRecent(track) }
                    await updates.check()
                }
        }
    }
}
