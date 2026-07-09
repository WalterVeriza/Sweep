import Foundation

struct UpdateInfo: Equatable {
    let latestVersion: String
    let releaseURL: String
    let releaseNotes: String?
    let isUpdateAvailable: Bool
}

enum UpdateCheckError: LocalizedError {
    case invalidURL
    case network
    case badResponse
    case noRelease

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid updates URL"
        case .network: return "Network error"
        case .badResponse: return "Bad response"
        case .noRelease: return "No release found"
        }
    }
}

/// Free update check via GitHub Releases API — no Apple Developer account, no Sparkle.
@MainActor
final class UpdateChecker: ObservableObject {
    @Published var isChecking = false
    @Published var lastResult: UpdateInfo?
    @Published var lastError: String?
    @Published var lastChecked: Date?

    /// `owner/repo` e.g. `walterveriza/sweep` → uses GitHub API
    /// or full `https://…` JSON endpoint returning `{ "version", "url", "notes"? }`
    func check(source: String, current: String = AppVersion.current) async {
        isChecking = true
        lastError = nil
        defer { isChecking = false }

        do {
            let info = try await Self.fetch(source: source, current: current)
            lastResult = info
            lastChecked = Date()
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "sweep.lastUpdateCheck")
        } catch {
            lastError = error.localizedDescription
            lastResult = nil
        }
    }

    /// Silent background check at most once per 24h
    func checkIfNeeded(source: String) async {
        let last = UserDefaults.standard.double(forKey: "sweep.lastUpdateCheck")
        if last > 0, Date().timeIntervalSince1970 - last < 86_400 {
            return
        }
        await check(source: source)
    }

    nonisolated private static func fetch(source: String, current: String) async throws -> UpdateInfo {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw UpdateCheckError.invalidURL }

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            if trimmed.contains("api.github.com") || trimmed.contains("github.com") && trimmed.contains("/releases") {
                return try await fetchGitHubURL(trimmed, current: current)
            }
            return try await fetchJSON(urlString: trimmed, current: current)
        }

        // owner/repo
        let api = "https://api.github.com/repos/\(trimmed)/releases/latest"
        return try await fetchGitHubURL(api, current: current)
    }

    nonisolated private static func fetchGitHubURL(_ urlString: String, current: String) async throws -> UpdateInfo {
        var urlStr = urlString
        // Convert github.com/owner/repo/releases → API
        if let range = urlStr.range(of: "github.com/"), !urlStr.contains("api.github.com") {
            let path = String(urlStr[range.upperBound...])
                .split(separator: "/")
                .prefix(2)
                .joined(separator: "/")
            urlStr = "https://api.github.com/repos/\(path)/releases/latest"
        }

        guard let url = URL(string: urlStr) else { throw UpdateCheckError.invalidURL }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Sweep/\(current)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw UpdateCheckError.network }
        if http.statusCode == 404 { throw UpdateCheckError.noRelease }
        guard (200...299).contains(http.statusCode) else { throw UpdateCheckError.badResponse }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw UpdateCheckError.badResponse
        }

        let tag = (json["tag_name"] as? String) ?? (json["name"] as? String) ?? ""
        guard !tag.isEmpty else { throw UpdateCheckError.noRelease }
        let html = (json["html_url"] as? String) ?? urlStr
        let notes = json["body"] as? String
        let newer = AppVersion.isNewer(tag, than: current)

        return UpdateInfo(
            latestVersion: tag.replacingOccurrences(of: "v", with: "", options: [.anchored, .caseInsensitive]),
            releaseURL: html,
            releaseNotes: notes,
            isUpdateAvailable: newer
        )
    }

    nonisolated private static func fetchJSON(urlString: String, current: String) async throws -> UpdateInfo {
        guard let url = URL(string: urlString) else { throw UpdateCheckError.invalidURL }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Sweep/\(current)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateCheckError.badResponse
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = json["version"] as? String else {
            throw UpdateCheckError.badResponse
        }
        let page = (json["url"] as? String) ?? urlString
        let notes = json["notes"] as? String
        return UpdateInfo(
            latestVersion: version,
            releaseURL: page,
            releaseNotes: notes,
            isUpdateAvailable: AppVersion.isNewer(version, than: current)
        )
    }
}
