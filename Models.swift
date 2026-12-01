import Foundation

/// Uma faixa do YouTube Music. `id` é o videoId.
struct Track: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var artist: String
    var album: String?
    var thumbnailURL: URL?
    var durationText: String?
}

/// Uma prateleira horizontal da tela "Ouvir Agora".
struct Shelf: Identifiable {
    let id = UUID()
    let title: String
    let tracks: [Track]
}

/// Fluxo de áudio resolvido para reprodução.
struct ResolvedStream {
    let url: URL
    let headers: [String: String]
    let bitrate: Int
}
