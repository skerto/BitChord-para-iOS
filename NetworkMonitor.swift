import Foundation
import Network

/// Observa a conexão (Wi‑Fi, dados móveis, Ethernet, VPN) e informa se é "cara" (dados móveis / hotspot).
/// O player usa isso para escolher um bitrate menor em redes móveis ou limitadas.
@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected = true
    @Published private(set) var isExpensive = false
    @Published private(set) var isConstrained = false

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "bitchord.network")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.isConnected = path.status == .satisfied
                self?.isExpensive = path.isExpensive
                self?.isConstrained = path.isConstrained
            }
        }
        monitor.start(queue: queue)
    }

    deinit { monitor.cancel() }

    /// Teto de bitrate (bits/s) conforme a rede atual.
    var bitrateCeiling: Int {
        (isExpensive || isConstrained) ? 70_000 : .max
    }
}
