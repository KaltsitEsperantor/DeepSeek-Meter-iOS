import Foundation
import Combine

final class SettingsStore: ObservableObject {
    @Published private(set) var settings: AppSettings

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.settings = Self.load(from: defaults)
    }

    // MARK: Setters

    func setLanguageCode(_ code: String) {
        update { $0.languageCode = code }
    }

    func setFontScale(_ scale: Double) {
        update { $0.fontScale = min(max(scale, 0.8), 1.5) }
    }

    func setCustomFontFileName(_ fileName: String?) {
        update { $0.customFontFileName = fileName }
    }

    func setRefreshInterval(_ seconds: Int) {
        update { $0.refreshIntervalSeconds = seconds }
    }

    func setTodayAlertEnabled(_ enabled: Bool) {
        update { $0.todayAlertEnabled = enabled }
    }

    func setTodayAlertThreshold(_ value: Double) {
        update { $0.todayAlertThreshold = max(0.0, value) }
    }

    func setLowBalanceAlertEnabled(_ enabled: Bool) {
        update { $0.lowBalanceAlertEnabled = enabled }
    }

    func setLowBalanceThreshold(_ value: Double) {
        update { $0.lowBalanceThreshold = max(0.0, value) }
    }

    func setLastTodayAlertKey(_ key: String) {
        update { $0.lastTodayAlertKey = key }
    }

    func setLowBalanceActive(_ active: Bool) {
        update { $0.lowBalanceActive = active }
    }

    func setRingRechargeColor(_ color: UInt32) {
        update { $0.ringRechargeColor = color }
    }

    func setRingBonusColor(_ color: UInt32) {
        update { $0.ringBonusColor = color }
    }

    func setRingUsedColor(_ color: UInt32) {
        update { $0.ringUsedColor = color }
    }

    func setRingTodayColor(_ color: UInt32) {
        update { $0.ringTodayColor = color }
    }

    func resetRingColors() {
        update {
            $0.ringRechargeColor = AppSettings.defaultRingRechargeColor
            $0.ringBonusColor = AppSettings.defaultRingBonusColor
            $0.ringUsedColor = AppSettings.defaultRingUsedColor
            $0.ringTodayColor = AppSettings.defaultRingTodayColor
        }
    }

    // MARK: Private

    /// Re-reads persisted values. Used when the app returns to the foreground
    /// so alert de-duplication keys written by a background refresh task are
    /// picked up.
    func reload() {
        let loaded = Self.load(from: defaults)
        if loaded != settings {
            settings = loaded
        }
    }

    private func update(_ transform: (inout AppSettings) -> Void) {
        var next = settings
        transform(&next)
        guard next != settings else { return }
        settings = next
        persist(next)
    }

    private func persist(_ value: AppSettings) {
        defaults.set(value.languageCode, forKey: Keys.languageCode)
        defaults.set(value.fontScale, forKey: Keys.fontScale)
        if let fileName = value.customFontFileName {
            defaults.set(fileName, forKey: Keys.customFontFileName)
        } else {
            defaults.removeObject(forKey: Keys.customFontFileName)
        }
        defaults.set(value.refreshIntervalSeconds, forKey: Keys.refreshSeconds)
        defaults.set(value.todayAlertEnabled, forKey: Keys.todayAlertEnabled)
        defaults.set(value.todayAlertThreshold, forKey: Keys.todayAlertThreshold)
        defaults.set(value.lowBalanceAlertEnabled, forKey: Keys.lowBalanceAlertEnabled)
        defaults.set(value.lowBalanceThreshold, forKey: Keys.lowBalanceThreshold)
        if let key = value.lastTodayAlertKey {
            defaults.set(key, forKey: Keys.lastTodayAlertKey)
        } else {
            defaults.removeObject(forKey: Keys.lastTodayAlertKey)
        }
        defaults.set(value.lowBalanceActive, forKey: Keys.lowBalanceActive)
        defaults.set(Int(value.ringRechargeColor), forKey: Keys.ringRechargeColor)
        defaults.set(Int(value.ringBonusColor), forKey: Keys.ringBonusColor)
        defaults.set(Int(value.ringUsedColor), forKey: Keys.ringUsedColor)
        defaults.set(Int(value.ringTodayColor), forKey: Keys.ringTodayColor)
    }

    static func load(from defaults: UserDefaults) -> AppSettings {
        var value = AppSettings()
        if let language = defaults.string(forKey: Keys.languageCode), !language.isEmpty {
            value.languageCode = language
        }
        if let scale = defaults.object(forKey: Keys.fontScale) as? NSNumber {
            value.fontScale = min(max(scale.doubleValue, 0.8), 1.5)
        }
        value.customFontFileName = defaults.string(forKey: Keys.customFontFileName)
        if let refresh = defaults.object(forKey: Keys.refreshSeconds) as? NSNumber {
            value.refreshIntervalSeconds = refresh.intValue
        }
        if defaults.object(forKey: Keys.todayAlertEnabled) != nil {
            value.todayAlertEnabled = defaults.bool(forKey: Keys.todayAlertEnabled)
        }
        if let threshold = defaults.object(forKey: Keys.todayAlertThreshold) as? NSNumber {
            value.todayAlertThreshold = threshold.doubleValue
        }
        if defaults.object(forKey: Keys.lowBalanceAlertEnabled) != nil {
            value.lowBalanceAlertEnabled = defaults.bool(forKey: Keys.lowBalanceAlertEnabled)
        }
        if let threshold = defaults.object(forKey: Keys.lowBalanceThreshold) as? NSNumber {
            value.lowBalanceThreshold = threshold.doubleValue
        }
        value.lastTodayAlertKey = defaults.string(forKey: Keys.lastTodayAlertKey)
        if defaults.object(forKey: Keys.lowBalanceActive) != nil {
            value.lowBalanceActive = defaults.bool(forKey: Keys.lowBalanceActive)
        }
        if let color = defaults.object(forKey: Keys.ringRechargeColor) as? NSNumber {
            value.ringRechargeColor = UInt32(truncatingIfNeeded: color.int64Value)
        }
        if let color = defaults.object(forKey: Keys.ringBonusColor) as? NSNumber {
            value.ringBonusColor = UInt32(truncatingIfNeeded: color.int64Value)
        }
        if let color = defaults.object(forKey: Keys.ringUsedColor) as? NSNumber {
            value.ringUsedColor = UInt32(truncatingIfNeeded: color.int64Value)
        }
        if let color = defaults.object(forKey: Keys.ringTodayColor) as? NSNumber {
            value.ringTodayColor = UInt32(truncatingIfNeeded: color.int64Value)
        }
        return value
    }

    private enum Keys {
        static let languageCode = "language_code"
        static let fontScale = "font_scale"
        static let customFontFileName = "custom_font_path"
        static let refreshSeconds = "refresh_seconds"
        static let todayAlertEnabled = "today_alert_enabled"
        static let todayAlertThreshold = "today_alert_threshold"
        static let lowBalanceAlertEnabled = "low_balance_alert_enabled"
        static let lowBalanceThreshold = "low_balance_threshold"
        static let lastTodayAlertKey = "last_today_alert_key"
        static let lowBalanceActive = "low_balance_active"
        static let ringRechargeColor = "ring_recharge_color"
        static let ringBonusColor = "ring_bonus_color"
        static let ringUsedColor = "ring_used_color"
        static let ringTodayColor = "ring_today_color"
    }
}
