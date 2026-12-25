import Foundation

// MARK: - Local calendar day

/// A local-timezone calendar day (year/month/day), used as a dictionary key and
/// for day-of-month / day-of-year calculations.
struct LocalDay: Hashable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = parts.year ?? 1970
        self.month = parts.month ?? 1
        self.day = parts.day ?? 1
    }

    static func today() -> LocalDay { LocalDay(date: Date()) }

    /// Midnight at the start of this day in the current time zone.
    var startOfDay: Date {
        let calendar = Calendar.current
        let raw = calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
        return calendar.startOfDay(for: raw)
    }

    var nextDayStart: Date {
        let calendar = Calendar.current
        return calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay)
    }

    var epochSeconds: Int64 { Int64(startOfDay.timeIntervalSince1970) }

    func addingDays(_ days: Int) -> LocalDay {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .day, value: days, to: startOfDay) ?? startOfDay
        return LocalDay(date: date)
    }

    func addingMonths(_ months: Int) -> LocalDay {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .month, value: months, to: startOfDay) ?? startOfDay
        return LocalDay(date: date)
    }

    var dayOfYear: Int {
        Calendar.current.ordinality(of: .day, in: .year, for: startOfDay) ?? 1
    }

    /// 0 = Monday ... 6 = Sunday
    var weekdayMondayFirst: Int {
        let weekday = Calendar.current.component(.weekday, from: startOfDay) // 1 = Sunday
        return (weekday + 5) % 7
    }

    var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: startOfDay)?.count ?? 30
    }

    var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }

    static func < (lhs: LocalDay, rhs: LocalDay) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }

    static func fromEpochSeconds(_ seconds: Int64) -> LocalDay {
        LocalDay(date: Date(timeIntervalSince1970: TimeInterval(seconds)))
    }
}

// MARK: - API models

struct MoneyAmount: Hashable {
    let currency: String
    let amount: Double
}

struct WalletBalance: Hashable {
    let currency: String
    let balance: Double
    let tokenEstimation: Int64?
}

struct AccountSummary: Hashable {
    let totalUsage: Double?
    let monthlyUsage: Double?
    let totalAvailableTokenEstimation: Int64?
    let normalWallets: [WalletBalance]
    let bonusWallets: [WalletBalance]
    let totalCosts: [MoneyAmount]
}

struct UsageRecord: Hashable {
    let apiKeyId: String
    let apiKeyName: String?
    let model: String
    let timeEpochSecond: Int64
    let requestCount: Int64
    let promptCacheHitToken: Int64
    let promptCacheMissToken: Int64
    let responseToken: Int64

    var inputToken: Int64 { promptCacheHitToken + promptCacheMissToken }
    var totalToken: Int64 { inputToken + responseToken }
}

struct CostRecord: Hashable {
    let currency: String
    let apiKeyId: String
    let apiKeyName: String?
    let model: String
    let timeEpochSecond: Int64
    let cost: Double
}

struct TokenStats: Hashable {
    let cost: Double
    let requests: Int64
    let inputTokens: Int64
    let outputTokens: Int64
    let cacheHitTokens: Int64
    let totalTokens: Int64

    static let empty = TokenStats(cost: 0, requests: 0, inputTokens: 0, outputTokens: 0, cacheHitTokens: 0, totalTokens: 0)
}

struct ModelUsage: Hashable, Identifiable {
    let model: String
    let requests: Int64
    let inputTokens: Int64
    let outputTokens: Int64
    let cacheHitTokens: Int64
    let totalTokens: Int64
    let costs: [MoneyAmount]

    var id: String { model }

    func costFor(_ currency: String) -> Double {
        costs.first(where: { $0.currency == currency })?.amount ?? 0.0
    }
}

struct TrendPoint: Hashable, Identifiable {
    let date: LocalDay
    let requests: Int64
    let promptCacheMissTokens: Int64
    let promptCacheHitTokens: Int64
    let outputTokens: Int64

    var id: String { date.iso }
    var inputTokens: Int64 { promptCacheMissTokens + promptCacheHitTokens }
    var totalTokens: Int64 { inputTokens + outputTokens }
}

struct CostBreakdownItem: Hashable, Identifiable {
    let label: String
    let amount: Double

    var id: String { label }
}

struct MonthlyConsumptionBreakdown: Hashable {
    let currency: String
    let total: Double
    let byApiKey: [CostBreakdownItem]
    let byModel: [CostBreakdownItem]
}

struct DailyCostPoint: Hashable {
    let date: LocalDay
    let amount: Double
}

struct AnnualCostHeatmap: Hashable {
    let year: Int
    let currency: String
    let days: [DailyCostPoint]
    let lastUpdated: Date
}

struct CostTrendPoint: Hashable, Identifiable {
    let date: LocalDay
    let byApiKey: [String: Double]
    let byModel: [String: Double]
    let byApiKeyModel: [String: Double]

    var id: String { date.iso }
    var total: Double { byApiKey.values.reduce(0, +) }
}

struct CurrencyBalance: Hashable {
    let currency: String
    let rechargeRemaining: Double
    let bonusRemaining: Double
    let used: Double
    let total: Double
    let todayCost: Double
    let monthCost: Double

    var remaining: Double { rechargeRemaining + bonusRemaining }
}

struct DashboardSnapshot: Hashable {
    let balances: [CurrencyBalance]
    let primaryCurrency: String
    let today: TokenStats
    let month: TokenStats
    let models: [ModelUsage]
    let trend: [TrendPoint]
    let costTrend: [CostTrendPoint]
    let consumptionBreakdown: MonthlyConsumptionBreakdown
    let totalAvailableTokenEstimation: Int64?
    let lastUpdated: Date

    var primaryBalance: CurrencyBalance? {
        balances.first(where: { $0.currency == primaryCurrency }) ?? balances.first
    }
}

// MARK: - Settings

struct AppSettings: Equatable {
    var languageCode: String = AppSettings.defaultLanguageCode
    var fontScale: Double = AppSettings.defaultFontScale
    var customFontFileName: String? = nil
    var refreshIntervalSeconds: Int = AppSettings.defaultRefreshSeconds
    var todayAlertEnabled: Bool = false
    var todayAlertThreshold: Double = 5.0
    var lowBalanceAlertEnabled: Bool = false
    var lowBalanceThreshold: Double = 10.0
    var lastTodayAlertKey: String? = nil
    var lowBalanceActive: Bool = false
    var ringRechargeColor: UInt32 = AppSettings.defaultRingRechargeColor
    var ringBonusColor: UInt32 = AppSettings.defaultRingBonusColor
    var ringUsedColor: UInt32 = AppSettings.defaultRingUsedColor
    var ringTodayColor: UInt32 = AppSettings.defaultRingTodayColor

    static let defaultLanguageCode = "zh"
    static let defaultFontScale = 1.0
    static let defaultRefreshSeconds = 60
    static let defaultRingRechargeColor: UInt32 = 0xFF0F766E
    static let defaultRingBonusColor: UInt32 = 0xFF7C3AED
    static let defaultRingUsedColor: UInt32 = 0xFFB45309
    static let defaultRingTodayColor: UInt32 = 0xFFC2410C

    static let refreshOptions: [Int] = [0, 15, 30, 60, 300, 600]
    static let fontScaleOptions: [Double] = [0.9, 1.0, 1.15, 1.3]
}

// MARK: - Service status

enum ServiceHealth: String {
    case operational = "Operational"
    case degraded = "Degraded"
    case partialOutage = "PartialOutage"
    case fullOutage = "FullOutage"
    case maintenance = "Maintenance"
    case unknown = "Unknown"
}

struct StatusComponent: Hashable, Identifiable {
    let id: String
    let name: String
    let description: String
    let sectionId: String?
    let health: ServiceHealth
    let uptimePercent: Double?
}

struct StatusSection: Hashable, Identifiable {
    let id: String
    let name: String
    let components: [StatusComponent]
}

struct StatusIncident: Hashable, Identifiable {
    let id: String
    let title: String
    let status: String
    let description: String
    let startEpochSecond: Int64?
    let closeEpochSecond: Int64?
    let affectedComponents: [String]
    let health: ServiceHealth
    /// Unique key for SwiftUI lists (incident ids can repeat across groups).
    let listKey: String
}

struct DeepSeekServiceStatus: Hashable {
    let overall: ServiceHealth
    let sections: [StatusSection]
    let ungroupedComponents: [StatusComponent]
    let activeIncidents: [StatusIncident]
    let recentIncidents: [StatusIncident]
    let lastUpdated: Date

    var isAbnormal: Bool {
        overall != .operational && overall != .unknown
    }
}

// MARK: - App update

struct AppUpdateInfo: Hashable {
    let latestVersion: String
    let releaseUrl: String
    let releaseNotes: String
}
