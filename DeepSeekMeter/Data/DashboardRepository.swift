import Foundation

final class DashboardRepository {
    private let api: DeepSeekAPI

    init(api: DeepSeekAPI = DeepSeekAPI()) {
        self.api = api
    }

    func loadDashboard(token: String) async throws -> DashboardSnapshot {
        let today = LocalDay.today()
        let monthStart = LocalDay(year: today.year, month: today.month, day: 1)
        let startEpochSecond = monthStart.epochSeconds
        let endEpochSecond = today.addingDays(1).epochSeconds
        let timezoneOffset = TimeZone.current.secondsFromGMT(for: Date())

        async let summaryTask = api.fetchAccountSummary(token: token)
        async let usageTask = api.fetchUsage(
            token: token,
            startEpochSecond: startEpochSecond,
            endEpochSecond: endEpochSecond,
            timezoneOffsetSeconds: timezoneOffset
        )
        async let costsTask = api.fetchCosts(
            token: token,
            startEpochSecond: startEpochSecond,
            endEpochSecond: endEpochSecond,
            timezoneOffsetSeconds: timezoneOffset
        )

        return try await buildSnapshot(
            summary: summaryTask,
            usageRecords: usageTask,
            costRecords: costsTask,
            today: today
        )
    }

    func buildSnapshot(
        summary: AccountSummary,
        usageRecords: [UsageRecord],
        costRecords: [CostRecord],
        today: LocalDay
    ) -> DashboardSnapshot {
        var rechargeByCurrency: [String: Double] = [:]
        var rechargeOrder: [String] = []
        for wallet in summary.normalWallets {
            if rechargeByCurrency[wallet.currency] == nil { rechargeOrder.append(wallet.currency) }
            rechargeByCurrency[wallet.currency, default: 0.0] += wallet.balance
        }
        var bonusByCurrency: [String: Double] = [:]
        var bonusOrder: [String] = []
        for wallet in summary.bonusWallets {
            if bonusByCurrency[wallet.currency] == nil { bonusOrder.append(wallet.currency) }
            bonusByCurrency[wallet.currency, default: 0.0] += wallet.balance
        }
        var usedByCurrency: [String: Double] = [:]
        var usedOrder: [String] = []
        for cost in summary.totalCosts {
            if usedByCurrency[cost.currency] == nil { usedOrder.append(cost.currency) }
            usedByCurrency[cost.currency, default: 0.0] += cost.amount
        }

        var currencies: [String] = []
        for currency in rechargeOrder + bonusOrder + usedOrder + costRecords.map({ $0.currency })
        where !currencies.contains(currency) {
            currencies.append(currency)
        }
        let primaryCurrency = choosePrimaryCurrency(currencies)

        let costDays: [(CostRecord, LocalDay)] = costRecords.map { ($0, LocalDay.fromEpochSeconds($0.timeEpochSecond)) }

        let balances: [CurrencyBalance] = currencies.map { currency in
            let rechargeRemaining = rechargeByCurrency[currency] ?? 0.0
            let bonusRemaining = bonusByCurrency[currency] ?? 0.0
            let used = usedByCurrency[currency] ?? 0.0
            let todayCost = costDays
                .filter { $0.0.currency == currency && $0.1 == today }
                .reduce(0.0) { $0 + $1.0.cost }
            let monthCost = costRecords
                .filter { $0.currency == currency }
                .reduce(0.0) { $0 + $1.cost }
            return CurrencyBalance(
                currency: currency,
                rechargeRemaining: rechargeRemaining,
                bonusRemaining: bonusRemaining,
                used: used,
                total: rechargeRemaining + bonusRemaining + used,
                todayCost: todayCost,
                monthCost: monthCost
            )
        }.sorted { lhs, rhs in
            if lhs.total != rhs.total { return lhs.total > rhs.total }
            return lhs.currency < rhs.currency
        }

        let usageDays: [(UsageRecord, LocalDay)] = usageRecords.map { ($0, LocalDay.fromEpochSeconds($0.timeEpochSecond)) }

        let todayStats = usageDays
            .filter { $0.1 == today }
            .map { $0.0 }
            .toTokenStats(
                cost: costDays
                    .filter { $0.0.currency == primaryCurrency && $0.1 == today }
                    .reduce(0.0) { $0 + $1.0.cost }
            )

        let monthStats = usageRecords.toTokenStats(
            cost: costRecords
                .filter { $0.currency == primaryCurrency }
                .reduce(0.0) { $0 + $1.cost }
        )

        return DashboardSnapshot(
            balances: balances,
            primaryCurrency: primaryCurrency,
            today: todayStats,
            month: monthStats,
            models: buildModels(usageRecords, costRecords: costRecords, primaryCurrency: primaryCurrency),
            trend: buildTrend(usageDays, today: today),
            costTrend: buildCostTrend(costDays, currency: primaryCurrency, today: today),
            consumptionBreakdown: buildConsumptionBreakdown(costRecords, currency: primaryCurrency),
            totalAvailableTokenEstimation: summary.totalAvailableTokenEstimation,
            lastUpdated: Date()
        )
    }

    func loadAnnualCostHeatmap(
        token: String,
        currency: String,
        year: Int = LocalDay.today().year
    ) async throws -> AnnualCostHeatmap {
        let today = LocalDay.today()
        let lastMonth = year == today.year ? today.month : 12
        let timezoneOffset = TimeZone.current.secondsFromGMT(for: Date())
        let months = Array(1...max(1, lastMonth))
        var records: [CostRecord] = []

        for startIndex in stride(from: 0, to: months.count, by: 4) {
            let chunk = Array(months[startIndex..<min(startIndex + 4, months.count)])
            let batchResults = try await withThrowingTaskGroup(of: [CostRecord].self) { group -> [[CostRecord]] in
                for month in chunk {
                    let startDay = LocalDay(year: year, month: month, day: 1)
                    let endDay: LocalDay
                    if year == today.year && month == lastMonth {
                        endDay = today.addingDays(1)
                    } else {
                        endDay = startDay.addingMonths(1)
                    }
                    let start = startDay.epochSeconds
                    let end = endDay.epochSeconds
                    let api = self.api
                    group.addTask {
                        try await api.fetchCosts(
                            token: token,
                            startEpochSecond: start,
                            endEpochSecond: end,
                            timezoneOffsetSeconds: timezoneOffset
                        )
                    }
                }
                var all: [[CostRecord]] = []
                for try await result in group {
                    all.append(result)
                }
                return all
            }
            for result in batchResults { records += result }
        }

        var byDay: [LocalDay: Double] = [:]
        for record in records where record.currency == currency {
            let day = LocalDay.fromEpochSeconds(record.timeEpochSecond)
            if day.year == year {
                byDay[day, default: 0.0] += record.cost
            }
        }

        let endDate = year == today.year ? today : LocalDay(year: year, month: 12, day: 31)
        var days: [DailyCostPoint] = []
        var cursor = LocalDay(year: year, month: 1, day: 1)
        while cursor <= endDate {
            days.append(DailyCostPoint(date: cursor, amount: byDay[cursor] ?? 0.0))
            cursor = cursor.addingDays(1)
        }

        return AnnualCostHeatmap(
            year: year,
            currency: currency,
            days: days,
            lastUpdated: Date()
        )
    }

    private func buildConsumptionBreakdown(
        _ costRecords: [CostRecord],
        currency: String
    ) -> MonthlyConsumptionBreakdown {
        var apiKeys: [String: Double] = [:]
        var models: [String: Double] = [:]
        var apiKeyOrder: [String] = []
        var modelOrder: [String] = []
        let filtered = costRecords.filter { $0.currency == currency }
        for record in filtered {
            let key: String
            if let name = record.apiKeyName, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                key = name
            } else if !record.apiKeyId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                key = record.apiKeyId
            } else {
                key = "untitled"
            }
            if apiKeys[key] == nil { apiKeyOrder.append(key) }
            apiKeys[key, default: 0.0] += record.cost
            if models[record.model] == nil { modelOrder.append(record.model) }
            models[record.model, default: 0.0] += record.cost
        }
        return MonthlyConsumptionBreakdown(
            currency: currency,
            total: filtered.reduce(0.0) { $0 + $1.cost },
            byApiKey: apiKeyOrder
                .map { CostBreakdownItem(label: $0, amount: apiKeys[$0] ?? 0.0) }
                .sorted { $0.amount > $1.amount },
            byModel: modelOrder
                .map { CostBreakdownItem(label: $0, amount: models[$0] ?? 0.0) }
                .sorted { $0.amount > $1.amount }
        )
    }

    private func choosePrimaryCurrency(_ currencies: [String]) -> String {
        if currencies.contains("CNY") { return "CNY" }
        if currencies.contains("USD") { return "USD" }
        if let first = currencies.first { return first }
        return "CNY"
    }

    private func buildModels(
        _ usageRecords: [UsageRecord],
        costRecords: [CostRecord],
        primaryCurrency: String
    ) -> [ModelUsage] {
        struct MutableModel {
            var requests: Int64 = 0
            var input: Int64 = 0
            var output: Int64 = 0
            var cacheHit: Int64 = 0
            var costs: [String: Double] = [:]
        }

        var models: [String: MutableModel] = [:]
        var order: [String] = []
        func ensure(_ name: String) -> MutableModel {
            if let existing = models[name] { return existing }
            order.append(name)
            return MutableModel()
        }

        for record in usageRecords {
            var model = ensure(record.model)
            model.requests += record.requestCount
            model.input += record.inputToken
            model.output += record.responseToken
            model.cacheHit += record.promptCacheHitToken
            models[record.model] = model
        }
        for record in costRecords {
            var model = ensure(record.model)
            model.costs[record.currency, default: 0.0] += record.cost
            models[record.model] = model
        }

        let result: [ModelUsage] = order.compactMap { name in
            guard let value = models[name] else { return nil }
            return ModelUsage(
                model: name,
                requests: value.requests,
                inputTokens: value.input,
                outputTokens: value.output,
                cacheHitTokens: value.cacheHit,
                totalTokens: value.input + value.output,
                costs: value.costs
                    .map { MoneyAmount(currency: $0.key, amount: $0.value) }
                    .sorted { $0.currency < $1.currency }
            )
        }
        return result.sorted { lhs, rhs in
            let lc = lhs.costFor(primaryCurrency)
            let rc = rhs.costFor(primaryCurrency)
            if lc != rc { return lc > rc }
            return lhs.totalTokens > rhs.totalTokens
        }
    }

    private func buildCostTrend(
        _ costDays: [(CostRecord, LocalDay)],
        currency: String,
        today: LocalDay
    ) -> [CostTrendPoint] {
        struct MutableCostTrend {
            var byApiKey: [String: Double] = [:]
            var byModel: [String: Double] = [:]
            var byApiKeyModel: [String: Double] = [:]
        }

        var values: [LocalDay: MutableCostTrend] = [:]
        for (record, day) in costDays where record.currency == currency {
            var bucket = values[day] ?? MutableCostTrend()
            let keyLabel: String
            if let name = record.apiKeyName, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                keyLabel = name
            } else if !record.apiKeyId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                keyLabel = record.apiKeyId
            } else {
                keyLabel = "untitled"
            }
            bucket.byApiKey[keyLabel, default: 0.0] += record.cost
            bucket.byModel[record.model, default: 0.0] += record.cost
            let combined = keyLabel + " / " + record.model
            bucket.byApiKeyModel[combined, default: 0.0] += record.cost
            values[day] = bucket
        }

        return (1...today.daysInMonth).map { dayOfMonth in
            let date = LocalDay(year: today.year, month: today.month, day: dayOfMonth)
            let bucket = values[date] ?? MutableCostTrend()
            return CostTrendPoint(
                date: date,
                byApiKey: bucket.byApiKey,
                byModel: bucket.byModel,
                byApiKeyModel: bucket.byApiKeyModel
            )
        }
    }

    private func buildTrend(_ usageDays: [(UsageRecord, LocalDay)], today: LocalDay) -> [TrendPoint] {
        struct MutableTrend {
            var requests: Int64 = 0
            var cacheMiss: Int64 = 0
            var cacheHit: Int64 = 0
            var output: Int64 = 0
        }

        var values: [LocalDay: MutableTrend] = [:]
        for (record, day) in usageDays {
            var value = values[day] ?? MutableTrend()
            value.requests += record.requestCount
            value.cacheMiss += record.promptCacheMissToken
            value.cacheHit += record.promptCacheHitToken
            value.output += record.responseToken
            values[day] = value
        }

        return (1...today.daysInMonth).map { dayOfMonth in
            let date = LocalDay(year: today.year, month: today.month, day: dayOfMonth)
            let value = values[date] ?? MutableTrend()
            return TrendPoint(
                date: date,
                requests: value.requests,
                promptCacheMissTokens: value.cacheMiss,
                promptCacheHitTokens: value.cacheHit,
                outputTokens: value.output
            )
        }
    }
}

private extension Array where Element == UsageRecord {
    func toTokenStats(cost: Double) -> TokenStats {
        TokenStats(
            cost: cost,
            requests: reduce(0) { $0 + $1.requestCount },
            inputTokens: reduce(0) { $0 + $1.inputToken },
            outputTokens: reduce(0) { $0 + $1.responseToken },
            cacheHitTokens: reduce(0) { $0 + $1.promptCacheHitToken },
            totalTokens: reduce(0) { $0 + $1.totalToken }
        )
    }
}
