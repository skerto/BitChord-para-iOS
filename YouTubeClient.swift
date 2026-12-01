import Foundation

enum YTError: LocalizedError {
    case offline
    case badResponse
    case noStream

    var errorDescription: String? {
        switch self {
        case .offline: return "Sem conexão com a internet."
        case .badResponse: return "Resposta inesperada do YouTube Music."
        case .noStream: return "Não foi possível obter o áudio desta faixa."
        }
    }
}

/// Cliente mínimo da API interna ("Innertube") usada pelo YouTube Music.
///
/// Atenção: é uma API não documentada e não oficial. O YouTube muda formatos e versões
/// de cliente com frequência; quando algo quebrar, comece atualizando as constantes abaixo.
final class YouTubeClient {
    static let shared = YouTubeClient()

    // Atualize estas versões quando as requisições começarem a falhar.
    private let musicClientVersion = "1.20250106.01.00"
    private let iosClientVersion = "19.45.4"
    private let iosUserAgent = "com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)"

    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.allowsCellularAccess = true            // funciona em dados móveis
        cfg.allowsConstrainedNetworkAccess = true  // modo de economia de dados
        cfg.allowsExpensiveNetworkAccess = true
        cfg.waitsForConnectivity = true            // espera a rede voltar em vez de falhar
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 60
        cfg.httpAdditionalHeaders = ["Accept-Language": "pt-BR,pt;q=0.9,en;q=0.8"]
        session = URLSession(configuration: cfg)
    }

    // MARK: - Busca

    func search(_ query: String) async throws -> [Track] {
        let body: [String: Any] = [
            "context": ["client": [
                "clientName": "WEB_REMIX",
                "clientVersion": musicClientVersion,
                "hl": "pt", "gl": "BR"
            ]],
            "query": query
        ]
        let json = try await post(path: "search", body: body, userAgent: nil, music: true)
        var items: [[String: Any]] = []
        collect(json, key: "musicResponsiveListItemRenderer", into: &items)
        var seen = Set<String>()
        return items.compactMap(parseTrack).filter { seen.insert($0.id).inserted }
    }

    // MARK: - Fluxo de áudio

    /// Resolve a URL direta de áudio (AAC/m4a) respeitando o teto de bitrate da rede.
    func resolveStream(videoId: String, bitrateCeiling: Int) async throws -> ResolvedStream {
        let body: [String: Any] = [
            "context": ["client": [
                "clientName": "IOS",
                "clientVersion": iosClientVersion,
                "deviceMake": "Apple",
                "deviceModel": "iPhone16,2",
                "osName": "iPhone",
                "osVersion": "18.1.0.22B83",
                "hl": "pt", "gl": "BR"
            ]],
            "videoId": videoId,
            "contentCheckOk": true,
            "racyCheckOk": true
        ]
        let json = try await post(path: "player", body: body, userAgent: iosUserAgent, music: false)
        guard let streaming = (json as? [String: Any])?["streamingData"] as? [String: Any],
              let formats = streaming["adaptiveFormats"] as? [[String: Any]] else {
            throw YTError.noStream
        }

        struct Candidate { let url: URL; let bitrate: Int }
        let audio: [Candidate] = formats.compactMap { f in
            guard let mime = f["mimeType"] as? String, mime.hasPrefix("audio/mp4"),
                  let s = f["url"] as? String, let url = URL(string: s) else { return nil }
            return Candidate(url: url, bitrate: (f["averageBitrate"] as? Int) ?? (f["bitrate"] as? Int) ?? 0)
        }.sorted { $0.bitrate < $1.bitrate }

        guard !audio.isEmpty else { throw YTError.noStream }
        // Melhor qualidade que cabe no teto; se nenhuma couber, a mais baixa.
        let chosen = audio.last(where: { $0.bitrate <= bitrateCeiling }) ?? audio[0]
        return ResolvedStream(url: chosen.url,
                              headers: ["User-Agent": iosUserAgent],
                              bitrate: chosen.bitrate)
    }

    // MARK: - HTTP com retentativa

    private func post(path: String, body: [String: Any], userAgent: String?, music: Bool) async throws -> Any {
        let host = music ? "music.youtube.com" : "www.youtube.com"
        var comps = URLComponents(string: "https://\(host)/youtubei/v1/\(path)")!
        comps.queryItems = [URLQueryItem(name: "prettyPrint", value: "false")]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("https://\(host)", forHTTPHeaderField: "Origin")
        if let ua = userAgent { req.setValue(ua, forHTTPHeaderField: "User-Agent") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        var lastError: Error = YTError.badResponse
        for attempt in 0..<3 {
            do {
                let (data, resp) = try await session.data(for: req)
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw YTError.badResponse
                }
                return try JSONSerialization.jsonObject(with: data)
            } catch let err as URLError where err.code == .notConnectedToInternet {
                throw YTError.offline
            } catch {
                lastError = error
                try? await Task.sleep(nanoseconds: UInt64(400_000_000 * (attempt + 1)))
            }
        }
        throw lastError
    }

    // MARK: - Parsing

    private func collect(_ node: Any, key: String, into out: inout [[String: Any]]) {
        if let dict = node as? [String: Any] {
            for (k, v) in dict {
                if k == key, let inner = v as? [String: Any] {
                    out.append(inner)
                } else {
                    collect(v, key: key, into: &out)
                }
            }
        } else if let arr = node as? [Any] {
            arr.forEach { collect($0, key: key, into: &out) }
        }
    }

    private func firstValue(in node: Any, key: String) -> Any? {
        if let dict = node as? [String: Any] {
            if let v = dict[key] { return v }
            for v in dict.values { if let f = firstValue(in: v, key: key) { return f } }
        } else if let arr = node as? [Any] {
            for v in arr { if let f = firstValue(in: v, key: key) { return f } }
        }
        return nil
    }

    private func runs(of column: [String: Any]) -> [String] {
        let renderer = column["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any]
        let text = renderer?["text"] as? [String: Any]
        let runs = text?["runs"] as? [[String: Any]] ?? []
        return runs.compactMap { $0["text"] as? String }
    }

    private func parseTrack(_ item: [String: Any]) -> Track? {
        guard let videoId = firstValue(in: item["overlay"] ?? [:], key: "videoId") as? String,
              let columns = item["flexColumns"] as? [[String: Any]], columns.count >= 2 else { return nil }

        let title = runs(of: columns[0]).joined()
        let details = runs(of: columns[1]).filter { $0 != " • " && $0 != "•" }
        guard !title.isEmpty else { return nil }

        let thumbs = firstValue(in: item["thumbnail"] ?? [:], key: "thumbnails") as? [[String: Any]]
        let thumb = (thumbs?.last?["url"] as? String).flatMap(URL.init(string:))

        // details normalmente: [tipo, artista, álbum, duração]; o tipo ("Música"/"Vídeo") é descartado.
        let rest = details.count > 1 ? Array(details.dropFirst()) : details
        return Track(id: videoId,
                     title: title,
                     artist: rest.first ?? "",
                     album: rest.count > 2 ? rest[1] : nil,
                     thumbnailURL: thumb,
                     durationText: rest.last.flatMap { $0.contains(":") ? $0 : nil })
    }
}
