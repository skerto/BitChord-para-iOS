import AVFoundation
import Combine
import MediaPlayer
import UIKit

@MainActor
final class PlayerManager: ObservableObject {
    @Published private(set) var current: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published var errorMessage: String?

    private(set) var queue: [Track] = []
    private var index = 0

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusCancellable: AnyCancellable?
    private var loadTask: Task<Void, Never>?

    var network: NetworkMonitor?
    /// Chamado quando uma faixa começa a carregar (usado para o histórico).
    var onTrackStarted: ((Track) -> Void)?

    init() {
        player.automaticallyWaitsToMinimizeStalling = true  // aguenta redes instáveis
        configureAudioSession()
        configureRemoteCommands()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.position = time.seconds.isFinite ? time.seconds : 0
                if let d = self.player.currentItem?.duration.seconds, d.isFinite { self.duration = d }
                self.isPlaying = self.player.timeControlStatus == .playing
                self.updateNowPlayingProgress()
            }
        }
    }

    // MARK: - Controles públicos

    func play(_ track: Track, in list: [Track]) {
        queue = list.isEmpty ? [track] : list
        index = queue.firstIndex(of: track) ?? 0
        start(queue[index])
    }

    func togglePlayPause() {
        if player.timeControlStatus == .playing { player.pause() } else { player.play() }
        isPlaying = player.timeControlStatus != .paused
    }

    func next() {
        guard !queue.isEmpty else { return }
        index = (index + 1) % queue.count
        start(queue[index])
    }

    func previous() {
        if position > 3 { seek(to: 0); return }
        guard !queue.isEmpty else { return }
        index = (index - 1 + queue.count) % queue.count
        start(queue[index])
    }

    func seek(to seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        position = seconds
    }

    // MARK: - Carregamento

    private func start(_ track: Track, isRetry: Bool = false) {
        loadTask?.cancel()
        current = track
        isLoading = true
        errorMessage = nil
        position = 0
        duration = 0
        updateNowPlayingInfo(track)
        if !isRetry { onTrackStarted?(track) }

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let ceiling = self.network?.bitrateCeiling ?? .max
                let stream = try await YouTubeClient.shared.resolveStream(videoId: track.id, bitrateCeiling: ceiling)
                try Task.checkCancellation()
                self.attach(stream: stream, track: track, isRetry: isRetry)
            } catch is CancellationError {
                return
            } catch {
                self.isLoading = false
                self.errorMessage = error.localizedDescription
            }
        }
    }

    private func attach(stream: ResolvedStream, track: Track, isRetry: Bool) {
        let asset = AVURLAsset(url: stream.url,
                               options: ["AVURLAssetHTTPHeaderFieldsKey": stream.headers])
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 0  // deixa o sistema decidir o buffer conforme a rede

        if let old = endObserver { NotificationCenter.default.removeObserver(old) }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in Task { @MainActor in self?.next() } }

        statusCancellable = item.publisher(for: \.status).sink { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                switch status {
                case .readyToPlay:
                    self.isLoading = false
                case .failed:
                    // URLs do YouTube expiram: tenta resolver de novo uma vez antes de desistir.
                    if !isRetry {
                        self.start(track, isRetry: true)
                    } else {
                        self.isLoading = false
                        self.errorMessage = "Falha ao reproduzir esta faixa."
                    }
                default: break
                }
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
    }

    // MARK: - Sessão de áudio, tela de bloqueio e fones

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, policy: .longFormAudio)
        try? session.setActive(true)
    }

    private func configureRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.play(); self?.isPlaying = true }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.pause(); self?.isPlaying = false }
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: e.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo(_ track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        if let album = track.album { info[MPMediaItemPropertyAlbumTitle] = album }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        guard let url = track.thumbnailURL else { return }
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data) else { return }
            let art = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            await MainActor.run {
                guard self.current?.id == track.id else { return }
                var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                info[MPMediaItemPropertyArtwork] = art
                MPNowPlayingInfoCenter.default().nowPlayingInfo = info
            }
        }
    }

    private func updateNowPlayingProgress() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = position
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
