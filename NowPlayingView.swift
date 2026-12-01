import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var scrubbing = false
    @State private var scrubValue = 0.0

    var body: some View {
        ZStack {
            background
            VStack(spacing: 22) {
                Capsule().fill(.secondary.opacity(0.5)).frame(width: 40, height: 5).padding(.top, 8)
                Spacer(minLength: 0)

                ArtworkView(url: player.current?.thumbnailURL, corner: 16)
                    .aspectRatio(1, contentMode: .fit)
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
                    .scaleEffect(player.isPlaying ? 1 : 0.86)   // efeito de "respirar" ao pausar
                    .animation(.spring(response: 0.45, dampingFraction: 0.75), value: player.isPlaying)
                    .padding(.horizontal, 8)

                Spacer(minLength: 0)
                titleRow
                scrubber
                controls
                if let message = player.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
                }
                RoutePicker().frame(width: 36, height: 36)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
            .frame(maxWidth: 560)   // evita esticar demais no iPad
        }
        .presentationDragIndicator(.hidden)
    }

    private var background: some View {
        ZStack {
            Color(.systemBackground)
            AsyncImage(url: player.current?.thumbnailURL) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill().blur(radius: 70).opacity(0.7)
                }
            }
            Rectangle().fill(.ultraThinMaterial)
        }
        .ignoresSafeArea()
    }

    private var titleRow: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(player.current?.title ?? "").font(.title3.bold()).lineLimit(2)
                Text(player.current?.artist ?? "").font(.body).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if let track = player.current {
                let fav = library.isFavorite(track)
                Button { library.toggleFavorite(track) } label: {
                    Image(systemName: fav ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundStyle(fav ? Theme.accent : .primary)
                }
            }
        }
    }

    private var scrubber: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { scrubbing ? scrubValue : player.position },
                    set: { scrubValue = $0 }
                ),
                in: 0...max(player.duration, 1),
                onEditingChanged: { editing in
                    if editing { scrubValue = player.position }
                    scrubbing = editing
                    if !editing { player.seek(to: scrubValue) }
                }
            )
            HStack {
                Text(formatTime(scrubbing ? scrubValue : player.position))
                Spacer()
                Text("-" + formatTime(max(player.duration - (scrubbing ? scrubValue : player.position), 0)))
            }
            .font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
    }

    private var controls: some View {
        HStack(spacing: 44) {
            Button { player.previous() } label: { Image(systemName: "backward.fill").font(.title) }
            Button { player.togglePlayPause() } label: {
                if player.isLoading {
                    ProgressView().controlSize(.large).frame(width: 64, height: 64)
                } else {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 52))
                }
            }
            Button { player.next() } label: { Image(systemName: "forward.fill").font(.title) }
        }
        .foregroundStyle(.primary)
    }
}
