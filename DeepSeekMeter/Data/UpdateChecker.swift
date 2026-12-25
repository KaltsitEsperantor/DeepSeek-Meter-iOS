import Foundation

struct UpdateChecker {
    private let releasesUrl: String

    init(releasesUrl: String = AppLinks.githubReleasesAPI) {
        self.releasesUrl = releasesUrl
    }

    func latestUpdate(currentVersion: String) async throws -> AppUpdateInfo? {
        guard let url = URL(string: releasesUrl) else {
            throw ApiError(code: -1, message: "Invalid releases URL")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("DeepSeekMeter-iOS", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(statusCode) else {
            throw ApiError(code: -statusCode, message: "GitHub API HTTP \(statusCode)")
        }
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw ApiError(code: -1, message: "GitHub API returned unreadable data")
        }
        if json.boolValue("draft") || json.boolValue("prerelease") { return nil }

        let tag = json.optString("tag_name")
        var latest = tag
        if latest.hasPrefix("v") { latest.removeFirst() }
        if latest.hasPrefix("V") { latest.removeFirst() }
        let trimmedLatest = latest.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedLatest.isEmpty || compareVersions(trimmedLatest, currentVersion) <= 0 {
            return nil
        }
        return AppUpdateInfo(
            latestVersion: trimmedLatest,
            releaseUrl: json.optString("html_url"),
            releaseNotes: json.optString("body")
        )
    }

    private func compareVersions(_ left: String, _ right: String) -> Int {
        func parts(_ value: String) -> [Int] {
            value
                .split(whereSeparator: { $0 == "." || $0 == "-" || $0 == "+" })
                .compactMap { Int($0) }
        }
        let a = parts(left)
        let b = parts(right)
        let size = max(a.count, b.count)
        for index in 0..<size {
            let av = index < a.count ? a[index] : 0
            let bv = index < b.count ? b[index] : 0
            if av != bv { return av < bv ? -1 : 1 }
        }
        return 0
    }
}
