import Foundation

final class StatusRepository {
    private let session: URLSession
    private let baseURL: String

    init(baseURL: String = "https://cn.statuspage.flashduty.com/api/status-page/6410630422455") {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        self.session = URLSession(configuration: configuration)
    }

    func fetchStatus() async throws -> DeepSeekServiceStatus {
        let now = Int64(Date().timeIntervalSince1970)
        async let activeTask = fetchActiveSummary()
        async let historyTask = fetchHistory(now: now)
        async let uptimesTask = fetchUptimes(now: now)

        let active = try await activeTask
        let history = (try? await historyTask) ?? []
        let uptimes = (try? await uptimesTask) ?? [:]
        return buildStatus(activeJson: active, history: history, uptimes: uptimes)
    }

    private func fetchActiveSummary() async throws -> [String: Any] {
        try await getJSON("\(baseURL)/summary/active")
    }

    private func fetchHistory(now: Int64) async throws -> [StatusIncident] {
        let start = now - 30 * 24 * 60 * 60
        let json = try await getJSON("\(baseURL)/change/list?start_at_seconds=\(start)&end_at_seconds=\(now)")
        let items = ((json["data"] as? [String: Any])?["items"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        return items.enumerated().map { index, item in
            parseIncident(item, idKey: "change_id", index: index, prefix: "history")
        }
    }

    private func fetchUptimes(now: Int64) async throws -> [String: Double] {
        let start = now - 90 * 24 * 60 * 60
        let json = try await getJSON("\(baseURL)/summary/structure?start_at_from_seconds=\(start)&start_at_to_seconds=\(now)")
        guard let data = json["data"] as? [String: Any] else { return [:] }
        var result: [String: Double] = [:]
        let array = (data["component_uptimes"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        for item in array {
            let id = item.anyString("component_id")
            if !id.isEmpty {
                result[id] = item.doubleValue("uptime") ?? 0.0
            }
        }
        return result
    }

    private func getJSON(_ url: String) async throws -> [String: Any] {
        guard let requestURL = URL(string: url) else {
            throw ApiError(code: -1, message: "Invalid status URL")
        }
        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("DeepSeekMeter/1.2 iOS", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(statusCode) else {
            throw ApiError(code: -statusCode, message: "Status API HTTP \(statusCode)")
        }
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw ApiError(code: -1, message: "Status API returned unreadable data")
        }
        return json
    }

    private func buildStatus(
        activeJson: [String: Any],
        history: [StatusIncident],
        uptimes: [String: Double]
    ) -> DeepSeekServiceStatus {
        let data = activeJson["data"] as? [String: Any]
        let page = data?["page"] as? [String: Any]
        let activeChanges = (data?["active_changes"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        var componentHealth: [String: ServiceHealth] = [:]
        var activeIncidents: [StatusIncident] = []

        for (index, change) in activeChanges.enumerated() {
            let incident = parseIncident(change, idKey: "change_id", index: index, prefix: "active")
            activeIncidents.append(incident)
            let affected = (change["affected_components"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
            for component in affected {
                let id = component.anyString("component_id")
                if !id.isEmpty {
                    componentHealth[id] = maxHealth(
                        componentHealth[id] ?? .operational,
                        healthFrom(component.optString("status"))
                    )
                }
            }
        }

        var allComponents: [StatusComponent] = []
        let components = (page?["components"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        for item in components {
            let id = item.anyString("component_id")
            let rawSection = item.optString("section_id")
            allComponents.append(
                StatusComponent(
                    id: id,
                    name: displayName(item.optString("name")),
                    description: displayName(item.optString("description")),
                    sectionId: rawSection.isEmpty ? nil : rawSection,
                    health: componentHealth[id] ?? .operational,
                    uptimePercent: uptimes[id]
                )
            )
        }

        var sections: [StatusSection] = []
        let sectionArray = (page?["sections"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        for item in sectionArray {
            let id = item.anyString("section_id")
            let sectionComponents = allComponents.filter { $0.sectionId == id }
            if !sectionComponents.isEmpty {
                sections.append(
                    StatusSection(
                        id: id,
                        name: displayName(item.optString("name")),
                        components: sectionComponents
                    )
                )
            }
        }

        let overall: ServiceHealth
        if activeIncidents.isEmpty {
            overall = .operational
        } else {
            let folded = componentHealth.values.reduce(ServiceHealth.operational) { maxHealth($0, $1) }
            overall = folded == .operational ? .degraded : folded
        }

        return DeepSeekServiceStatus(
            overall: overall,
            sections: sections,
            ungroupedComponents: allComponents.filter { $0.sectionId == nil },
            activeIncidents: activeIncidents,
            recentIncidents: Array(history.prefix(10)),
            lastUpdated: Date()
        )
    }

    private func parseIncident(
        _ item: [String: Any],
        idKey: String,
        index: Int,
        prefix: String
    ) -> StatusIncident {
        let affected = (item["affected_components"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        let names = affected
            .map { displayName($0.optString("name")) }
            .filter { !$0.isEmpty }

        let title = displayName(item.optString("title"))
        var healthCandidates: [ServiceHealth] = []
        for component in affected {
            healthCandidates.append(healthFrom(component.optString("status")))
        }
        let updates = (item["updates"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        for update in updates {
            let changes = (update["component_changes"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
            for change in changes {
                healthCandidates.append(healthFrom(change.optString("status")))
            }
        }
        let detected = healthCandidates
            .filter { $0 != .unknown }
            .reduce(ServiceHealth.operational) { maxHealth($0, $1) }
        let health: ServiceHealth
        if detected == .operational {
            health = inferIncidentHealth(
                title: title,
                type: item.optString("type"),
                status: item.optString("status")
            )
        } else {
            health = detected
        }
        let id = item.anyString(idKey)
        let start = item.longValue("start_at_seconds")
        let close = item.longValue("close_at_seconds")
        return StatusIncident(
            id: id,
            title: title,
            status: item.optString("status"),
            description: displayName(item.optString("description")),
            startEpochSecond: (start ?? 0) > 0 ? start : nil,
            closeEpochSecond: (close ?? 0) > 0 ? close : nil,
            affectedComponents: names,
            health: health,
            listKey: "\(prefix)-\(index)-\(id)"
        )
    }

    private func displayName(_ value: String) -> String {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return value }
        let chinese: String
        if let open = value.range(of: "(") {
            chinese = String(value[..<open.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            chinese = value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var english = ""
        if let open = value.range(of: "("), let close = value.range(of: ")", range: open.upperBound..<value.endIndex) {
            english = String(value[open.upperBound..<close.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !chinese.isEmpty && !english.isEmpty {
            return "\(chinese) / \(english)"
        }
        return value
    }

    private func inferIncidentHealth(title: String, type: String, status: String) -> ServiceHealth {
        let value = "\(title) \(type) \(status)".lowercased()
        let fullOutage = ["全面中断", "完全不可用", "服务不可用", "full outage", "unavailable"]
        let partialOutage = ["部分中断", "部分不可用", "partially", "partial outage"]
        let degraded = ["性能下降", "性能受损", "degraded", "performance"]
        let maintenance = ["维护", "maintenance"]
        if fullOutage.contains(where: { value.contains($0) }) { return .fullOutage }
        if partialOutage.contains(where: { value.contains($0) }) { return .partialOutage }
        if degraded.contains(where: { value.contains($0) }) { return .degraded }
        if maintenance.contains(where: { value.contains($0) }) { return .maintenance }
        return .degraded
    }

    private func healthFrom(_ value: String) -> ServiceHealth {
        switch value.lowercased() {
        case "operational": return .operational
        case "degraded": return .degraded
        case "partial_outage": return .partialOutage
        case "full_outage": return .fullOutage
        case "maintenance": return .maintenance
        default: return .unknown
        }
    }

    private func maxHealth(_ a: ServiceHealth, _ b: ServiceHealth) -> ServiceHealth {
        func rank(_ value: ServiceHealth) -> Int {
            switch value {
            case .operational: return 0
            case .degraded: return 1
            case .maintenance, .partialOutage: return 2
            case .fullOutage: return 3
            case .unknown: return 1
            }
        }
        return rank(b) > rank(a) ? b : a
    }
}
