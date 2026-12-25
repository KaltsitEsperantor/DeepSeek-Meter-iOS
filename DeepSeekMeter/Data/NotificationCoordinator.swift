import Foundation
import UserNotifications

@MainActor
final class NotificationCoordinator {
    private let settingsStore: SettingsStore

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
    }

    func evaluate(snapshot: DashboardSnapshot, settings: AppSettings) async {
        guard let balance = snapshot.primaryBalance else { return }
        let currency = balance.currency
        let strings = stringsFor(settings.languageCode)

        if settings.todayAlertEnabled && balance.todayCost >= settings.todayAlertThreshold {
            let date = LocalDay.today().iso
            let key = "\(date)|\(currency)|\(settings.todayAlertThreshold)"
            if settings.lastTodayAlertKey != key {
                let sent = await send(
                    id: Self.todayAlertId,
                    title: strings[S.todayAlertTitle],
                    body: strings.format(S.todayAlertText, [
                        "0": formatMoney(balance.todayCost, currency: currency),
                        "1": formatMoney(settings.todayAlertThreshold, currency: currency),
                    ])
                )
                if sent {
                    settingsStore.setLastTodayAlertKey(key)
                }
            }
        }

        if settings.lowBalanceAlertEnabled && balance.remaining < settings.lowBalanceThreshold {
            if !settings.lowBalanceActive {
                let sent = await send(
                    id: Self.lowBalanceId,
                    title: strings[S.lowBalanceTitle],
                    body: strings.format(S.lowBalanceText, [
                        "0": formatMoney(balance.remaining, currency: currency),
                        "1": formatMoney(settings.lowBalanceThreshold, currency: currency),
                    ])
                )
                if sent {
                    settingsStore.setLowBalanceActive(true)
                }
            }
        } else if settings.lowBalanceActive {
            settingsStore.setLowBalanceActive(false)
        }
    }

    @discardableResult
    private func send(id: String, title: String, body: String) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let authorization = await center.notificationSettings().authorizationStatus
        guard authorization == .authorized || authorization == .provisional || authorization == .ephemeral else {
            return false
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        do {
            try await center.add(request)
            return true
        } catch {
            // A notification failure must never crash the app or block a refresh.
            return false
        }
    }

    private static let todayAlertId = "deepseek_meter_today_alert"
    private static let lowBalanceId = "deepseek_meter_low_balance"
}
