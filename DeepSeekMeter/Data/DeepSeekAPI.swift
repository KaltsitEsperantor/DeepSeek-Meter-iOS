import Foundation

struct ApiError: Error, LocalizedError {
    /// Positive values are API business codes (e.g. 40002/40003 for an invalid
    /// session); negative values are HTTP / parsing failures.
    let code: Int
    let message: String

    var errorDescription: String? { message }

    var isSessionExpired: Bool { code == 40002 || code == 40003 }
}

final class DeepSeekAPI {
    private let session: URLSession
    private let baseURL: String

    init(baseURL: String = "https://platform.deepseek.com") {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        self.session = URLSession(configuration: configuration)
    }

    func fetchAccountSummary(token: String) async throws -> AccountSummary {
        parseSummary(try await getJSON(path: "/api/v0/users/get_user_summary", token: token))
    }

    func fetchUsage(
        token: String,
        startEpochSecond: Int64,
        endEpochSecond: Int64,
        timezoneOffsetSeconds: Int
    ) async throws -> [UsageRecord] {
        let json = try await getJSON(
            path: "/api/v0/usage/by_api_key/amount",
            token: token,
            query: [
                "start": String(startEpochSecond),
                "end": String(endEpochSecond),
                "tz": String(timezoneOffsetSeconds),
            ]
        )
        return parseUsage(json)
    }

    func fetchCosts(
        token: String,
        startEpochSecond: Int64,
        endEpochSecond: Int64,
        timezoneOffsetSeconds: Int
    ) async throws -> [CostRecord] {
        let json = try await getJSON(
            path: "/api/v0/usage/by_api_key/cost",
            token: token,
            query: [
                "start": String(startEpochSecond),
                "end": String(endEpochSecond),
                "tz": String(timezoneOffsetSeconds),
            ]
        )
        return parseCosts(json)
    }

    private func getJSON(
        path: String,
        token: String,
        query: [String: String] = [:]
    ) async throws -> [String: Any] {
        guard var components = URLComponents(string: baseURL + path) else {
            throw ApiError(code: -1, message: "Invalid request URL")
        }
        if !query.isEmpty {
            components.queryItems = query
                .sorted { $0.key < $1.key }
                .map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else {
            throw ApiError(code: -1, message: "Invalid request URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue("DeepSeekMeter/1.0 iOS", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        }

        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(statusCode) else {
            throw ApiError(code: -statusCode, message: "Server returned HTTP \(statusCode)")
        }
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw ApiError(code: -1, message: "The server returned unreadable data")
        }
        let code = json.intValue("code", fallback: 0)
        if code != 0 {
            throw ApiError(code: code, message: json.stringValue("msg") ?? "API request failed")
        }
        return json
    }

    private func parseSummary(_ json: [String: Any]) -> AccountSummary {
        let data = json.bizData()
        return AccountSummary(
            totalUsage: data.doubleValue("total_usage"),
            monthlyUsage: data.doubleValue("monthly_usage"),
            totalAvailableTokenEstimation: data.longValue("total_available_token_estimation"),
            normalWallets: wallets(data["normal_wallets"]),
            bonusWallets: wallets(data["bonus_wallets"]),
            totalCosts: objects(data["total_costs"]).map { item in
                MoneyAmount(
                    currency: item.stringValue("currency") ?? "CNY",
                    amount: item.doubleValue("amount") ?? 0.0
                )
            }
        )
    }

    private func wallets(_ value: Any?) -> [WalletBalance] {
        objects(value).map { item in
            WalletBalance(
                currency: item.stringValue("currency") ?? "CNY",
                balance: item.doubleValue("balance") ?? 0.0,
                tokenEstimation: item.longValue("token_estimation")
            )
        }
    }

    private func parseUsage(_ json: [String: Any]) -> [UsageRecord] {
        var records: [UsageRecord] = []
        let series = objects(json.bizData()["series"])
        for item in series {
            let apiKey = item["api_key"] as? [String: Any]
            let apiKeyId = apiKey?.stringValue("tracking_id") ?? "untracked"
            let apiKeyName = apiKey?.stringValue("name")
            let model = item.stringValue("model") ?? "unknown"
            for bucket in objects(item["buckets"]) {
                guard let usage = bucket["usage"] as? [String: Any],
                      let time = bucket.longValue("time") else { continue }
                records.append(
                    UsageRecord(
                        apiKeyId: apiKeyId,
                        apiKeyName: apiKeyName,
                        model: model,
                        timeEpochSecond: time,
                        requestCount: usage.longValue("REQUEST") ?? 0,
                        promptCacheHitToken: usage.longValue("PROMPT_CACHE_HIT_TOKEN") ?? 0,
                        promptCacheMissToken: usage.longValue("PROMPT_CACHE_MISS_TOKEN") ?? 0,
                        responseToken: usage.longValue("RESPONSE_TOKEN") ?? 0
                    )
                )
            }
        }
        return records
    }

    private func parseCosts(_ json: [String: Any]) -> [CostRecord] {
        var records: [CostRecord] = []
        let currencies = objects(json.bizData()["data"])
        for currencyBlock in currencies {
            let currency = currencyBlock.stringValue("currency") ?? "CNY"
            for item in objects(currencyBlock["series"]) {
                let apiKey = item["api_key"] as? [String: Any]
                let apiKeyId = apiKey?.stringValue("tracking_id") ?? "untracked"
                let apiKeyName = apiKey?.stringValue("name")
                let model = item.stringValue("model") ?? "unknown"
                for bucket in objects(item["buckets"]) {
                    guard let time = bucket.longValue("time") else { continue }
                    records.append(
                        CostRecord(
                            currency: currency,
                            apiKeyId: apiKeyId,
                            apiKeyName: apiKeyName,
                            model: model,
                            timeEpochSecond: time,
                            cost: bucket.doubleValue("cost") ?? 0.0
                        )
                    )
                }
            }
        }
        return records
    }
}

// MARK: - JSON helpers

private func objects(_ value: Any?) -> [[String: Any]] {
    (value as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
}

extension Dictionary where Key == String, Value == Any {
    func bizData() -> [String: Any] {
        let data = self["data"] as? [String: Any]
        return (data?["biz_data"] as? [String: Any]) ?? [:]
    }

    func stringValue(_ name: String) -> String? {
        guard let value = self[name], !(value is NSNull) else { return nil }
        guard let text = value as? String else { return nil }
        return (text.isEmpty || text == "null") ? nil : text
    }

    /// Like Kotlin's `optString`, returning "" for missing / non-string values.
    func optString(_ name: String) -> String {
        guard let value = self[name], !(value is NSNull) else { return "" }
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    /// Converts an id that may be a string or number to a string.
    func anyString(_ name: String) -> String {
        optString(name)
    }

    func doubleValue(_ name: String) -> Double? {
        guard let value = self[name], !(value is NSNull) else { return nil }
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text) }
        return nil
    }

    func longValue(_ name: String) -> Int64? {
        guard let value = self[name], !(value is NSNull) else { return nil }
        if let number = value as? NSNumber { return number.int64Value }
        if let text = value as? String { return Int64(text) }
        return nil
    }

    func intValue(_ name: String, fallback: Int = 0) -> Int {
        guard let value = self[name], !(value is NSNull) else { return fallback }
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text) ?? fallback }
        return fallback
    }

    func boolValue(_ name: String) -> Bool {
        guard let value = self[name], !(value is NSNull) else { return false }
        if let number = value as? NSNumber { return number.boolValue }
        if let text = value as? String { return text.lowercased() == "true" }
        return false
    }
}
