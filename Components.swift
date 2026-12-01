import AVKit
import SwiftUI

enum Theme {
    static let accent = Color(red: 0.98, green: 0.17, blue: 0.29)
}

struct ArtworkView: View {
    let url: URL?
    var size: CGFloat? = nil
    var corner: CGFloat = 10

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            default:
                ZStack {
                    LinearGradient(colors: [Color(white: 0.35), Color(white: 0.18)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note").foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

struct TrackRow: View {
    let track: Track
    let list: [Track]
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        Button {
            player.play(track, in: list)
        } label: {
            HStack(spacing: 12) {
                ArtworkView(url: track.thumbnailURL, size: 52, corner: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.body)
                        .lineLimit(1)
                        .foregroundStyle(player.current?.id == track.id ? Theme.accent : .primary)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if let d = track.durationText {
                    Text(d).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            let fav = library.isFavorite(track)
            Button {
                library.toggleFavorite(track)
            } label: {
                Label(fav ? "Remover dos favoritos" : "Adicionar aos favoritos",
                      systemImage: fav ? "heart.slash" : "heart")
            }
        }
    }
}

/// Mini player translúcido, fixo acima da barra de abas (ou no rodapé do detalhe no iPad).
struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerManager
    let onTap: () -> Void

    var body: some View {
        if let track = player.current {
            HStack(spacing: 12) {
                ArtworkView(url: track.thumbnailURL, size: 44, corner: 8)
                Text(track.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer()
                if player.isLoading {
                    ProgressView()
                } else {
                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title3)
                    }
                }
                Button { player.next() } label: { Image(systemName: "forward.fill").font(.title3) }
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
        }
    }
}

extension View {
    func miniPlayerInset(onTap: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView(onTap: onTap) }
    }
}

/// Botão do AirPlay (HomePod, Apple TV, fones Bluetooth etc.).
struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.activeTintColor = UIColor(Theme.accent)
        v.tintColor = .label
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds)
    return String(format: "%d:%02d", s / 60, s % 60)
}
