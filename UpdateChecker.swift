import Foundation

/// Consulta a última Release do GitHub e avisa quando há versão nova.
///
/// O iOS não permite que um app se atualize sozinho fora da App Store/TestFlight.
/// Por isso o app só detecta a versão nova e abre a página da Release (ou a fonte do
/// AltStore/SideStore, se você a publicar lá). Defina `UpdateRepo` ("dono/nome") no project.yml.
@MainActor
final class UpdateChecker: ObservableObject {
    struct Release: Decodable, Identifiable {
        let tag_name: String
        let html_url: String
        let body: String?
        var id: String { tag_name }
        var version: String { tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV")) }
        var url: URL? { URL(string: html_url) }
    }

    @Published var available: Release?

    func check() async {
        guard let repo = Bundle.main.object(forInfoDictionaryKey: "UpdateRepo") as? String,
              !repo.isEmpty,
              let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else { return }

        var req = URLRequest(url: url)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let release = try? JSONDecoder().decode(Release.self, from: data) else { return }

        let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        if release.version.compare(installed, options: .numeric) == .orderedDescending {
            available = release
        }
    }
}
