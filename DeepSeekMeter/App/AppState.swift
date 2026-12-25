import Foundation
import SwiftUI
import Combine
import UIKit
import UserNotifications

enum AppSection: String {
    case overview
    case models
    case status
    case settings
}

struct MainUiState {
    var checkingSession: Bool = true
    var isLoggedIn: Bool = false
    var showLogin: Bool = false
    var authenticating: Bool = false
    var refreshing: Bool = false
    var dashboard: DashboardSnapshot? = nil
    var settings: AppSettings = AppSettings()
    var errorMessage: String? = nil
    var lastUpdated: Date? = nil
    var serviceStatus: DeepSeekServiceStatus? = nil
    var statusLoading: Bool = true
    var statusError: String? = nil
    var statusBannerDismissed: Bool = false
    var updateInfo: AppUpdateInfo? = nil
    var updateChecking: Bool = false
    var updateMessage: String? = nil
    var annualHeatmap: AnnualCostHeatmap? = nil
    var annualHeatmapLoading: Bool = false
    var annualHeatmapError: String? = nil
    var fontImporting: Bool = false
    var fontMessage: String? = nil
    var notificationPermissionGranted: Bool = false
    /// PostScript name of the registered custom font, if any.
    var customFontName: String? = nil
}

@MainActor
final class AppState: ObservableObject {
    @Published var state = MainUiState()

    let settingsStore: SettingsStore
    private let repository = DashboardRepository()
    private let statusRepository = StatusRepository()
    private let updateChecker = UpdateChecker()
    private let notificationCoordinator: NotificationCoordinator

    private var activeSessionToken: String?
    private var rejectedTokenHash: String?
    private var refreshLoopTask: Task<Void, Never>?
    private var statusLoopTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var resolvedFontFileName: String?

    init() {
        let store = SettingsStore()
        settingsStore = store
        notificationCoordinator = NotificationCoordinator(settingsStore: store)
        state.settings = store.settings
        state.customFontName = FontRegistry.resolveCustomFont(fileName: store.settings.customFontFileName)
        resolvedFontFileName = store.settings.customFontFileName
        observeSettings()
        observeSession()
        startStatusPolling()
        checkForUpdates(manual: false)
        restartRefreshLoop(interval: store.settings.refreshIntervalSeconds)
        BackgroundRefresh.schedule(intervalSeconds: store.settings.refreshIntervalSeconds)
        refreshNotificationPermission()
    }

    // MARK: - Session

    private func observeSession() {
        let token = TokenStore.read()
        activeSessionToken = token
        state.checkingSession = false
        if let token = token, !token.isEmpty {
            state.isLoggedIn = true
            refreshInternal(token: token)
        } else {
            state.isLoggedIn = false
            state.dashboard = nil
            state.refreshing = false
        }
    }

    private func observeSettings() {
        settingsStore.$settings
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newValue in
                guard let self = self else { return }
                Task { @MainActor in
                    self.applySettings(newValue)
                }
            }
            .store(in: &cancellables)
    }

    private func applySettings(_ newValue: AppSettings) {
        state.settings = newValue
        if resolvedFontFileName != newValue.customFontFileName {
            resolvedFontFileName = newValue.customFontFileName
            state.customFontName = FontRegistry.resolveCustomFont(fileName: newValue.customFontFileName)
        }
        restartRefreshLoop(interval: newValue.refreshIntervalSeconds)
        BackgroundRefresh.schedule(intervalSeconds: newValue.refreshIntervalSeconds)
    }

    private func restartRefreshLoop(interval: Int) {
        refreshLoopTask?.cancel()
        refreshLoopTask = nil
        guard interval > 0 else { return }
        refreshLoopTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
                if Task.isCancelled { break }
                guard let self = self, self.state.isLoggedIn, let token = self.activeSessionToken else { continue }
                self.refreshInternal(token: token)
            }
        }
    }

    func refresh() {
        guard let token = activeSessionToken else { return }
        refreshInternal(token: token)
    }

    private func refreshInternal(token: String) {
        if state.refreshing { return }
        state.refreshing = true
        Task {
            do {
                let snapshot = try await repository.loadDashboard(token: token)
                applySuccessfulSnapshot(snapshot)
                await notificationCoordinator.evaluate(snapshot: snapshot, settings: state.settings)
            } catch let error as ApiError {
                if error.isSessionExpired {
                    activeSessionToken = nil
                    TokenStore.clear()
                    state.isLoggedIn = false
                    state.showLogin = false
                    state.refreshing = false
                    state.authenticating = false
                    state.dashboard = nil
                    state.errorMessage = stringsFor(state.settings.languageCode)[S.errorSessionExpired]
                } else {
                    state.refreshing = false
                    state.errorMessage = stringsFor(state.settings.languageCode)
                        .format(S.errorRefresh, ["0": error.message])
                }
            } catch {
                state.refreshing = false
                state.errorMessage = stringsFor(state.settings.languageCode)[S.errorRefreshNetwork]
            }
        }
    }

    private func applySuccessfulSnapshot(_ snapshot: DashboardSnapshot) {
        state.isLoggedIn = true
        state.showLogin = false
        state.authenticating = false
        state.refreshing = false
        state.dashboard = snapshot
        state.errorMessage = nil
        state.lastUpdated = snapshot.lastUpdated
    }

    func onWebSessionToken(_ rawToken: String) {
        if state.authenticating { return }
        guard let token = normalizeToken(rawToken) else {
            state.errorMessage = stringsFor(state.settings.languageCode)[S.errorSessionRead]
            return
        }
        let tokenHash = sha256Hex(token)
        if tokenHash == rejectedTokenHash { return }

        state.authenticating = true
        state.errorMessage = nil
        Task {
            do {
                let snapshot = try await repository.loadDashboard(token: token)
                activeSessionToken = token
                rejectedTokenHash = nil
                TokenStore.save(token)
                applySuccessfulSnapshot(snapshot)
                await notificationCoordinator.evaluate(snapshot: snapshot, settings: state.settings)
            } catch let error as ApiError {
                if error.isSessionExpired {
                    rejectedTokenHash = tokenHash
                }
                state.authenticating = false
                state.errorMessage = error.isSessionExpired
                    ? nil
                    : stringsFor(state.settings.languageCode).format(S.errorLoginValidation, ["0": error.message])
            } catch {
                state.authenticating = false
                state.errorMessage = stringsFor(state.settings.languageCode)[S.errorLoginNetwork]
            }
        }
    }

    func openLogin() {
        state.showLogin = true
        state.errorMessage = nil
    }

    func cancelLogin() {
        state.showLogin = false
    }

    func logout() {
        activeSessionToken = nil
        rejectedTokenHash = nil
        TokenStore.clear()
        state.isLoggedIn = false
        state.showLogin = false
        state.dashboard = nil
        state.refreshing = false
        state.authenticating = false
        state.errorMessage = nil
        state.lastUpdated = nil
        state.annualHeatmap = nil
        state.annualHeatmapLoading = false
        state.annualHeatmapError = nil
    }

    func clearError() {
        state.errorMessage = nil
    }

    private func normalizeToken(_ value: String) -> String? {
        let trimmed = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        guard trimmed.count >= 20, trimmed != "null" else { return nil }
        return trimmed
    }

    // MARK: - Settings

    func setLanguageCode(_ code: String) {
        settingsStore.setLanguageCode(code)
    }

    func setFontScale(_ scale: Double) {
        settingsStore.setFontScale(scale)
    }

    func setRefreshInterval(_ seconds: Int) {
        settingsStore.setRefreshInterval(seconds)
    }

    func setTodayAlertThreshold(_ value: Double) {
        settingsStore.setTodayAlertThreshold(value)
    }

    func setLowBalanceThreshold(_ value: Double) {
        settingsStore.setLowBalanceThreshold(value)
    }

    func setRingRechargeColor(_ color: UInt32) {
        settingsStore.setRingRechargeColor(color)
    }

    func setRingBonusColor(_ color: UInt32) {
        settingsStore.setRingBonusColor(color)
    }

    func setRingUsedColor(_ color: UInt32) {
        settingsStore.setRingUsedColor(color)
    }

    func setRingTodayColor(_ color: UInt32) {
        settingsStore.setRingTodayColor(color)
    }

    func resetRingColors() {
        settingsStore.resetRingColors()
    }

    // MARK: - Notifications

    func refreshNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let granted: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                granted = true
            default:
                granted = false
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                if self.state.notificationPermissionGranted != granted {
                    self.state.notificationPermissionGranted = granted
                }
            }
        }
    }

    private func requestNotificationPermission(today: Bool, lowBalance: Bool) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.state.notificationPermissionGranted = granted
                if granted {
                    if today { self.settingsStore.setTodayAlertEnabled(true) }
                    if lowBalance { self.settingsStore.setLowBalanceAlertEnabled(true) }
                }
            }
        }
    }

    func setTodayAlertEnabled(_ enabled: Bool) {
        if enabled {
            requestNotificationPermission(today: true, lowBalance: false)
        } else {
            settingsStore.setTodayAlertEnabled(false)
        }
    }

    func setLowBalanceAlertEnabled(_ enabled: Bool) {
        if enabled {
            requestNotificationPermission(today: false, lowBalance: true)
        } else {
            settingsStore.setLowBalanceAlertEnabled(false)
        }
    }

    func openNotificationSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Service status

    private func startStatusPolling() {
        statusLoopTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self = self else { break }
                await self.refreshStatusInternal(showLoading: self.state.serviceStatus == nil)
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            }
        }
    }

    func refreshStatus() {
        Task { await refreshStatusInternal(showLoading: true) }
    }

    private func refreshStatusInternal(showLoading: Bool) async {
        if showLoading { state.statusLoading = true }
        do {
            let status = try await statusRepository.fetchStatus()
            let previousSignature = state.serviceStatus.map { current in
                current.overall.rawValue + current.activeIncidents.map({ $0.id }).joined()
            }
            let newSignature = status.overall.rawValue + status.activeIncidents.map({ $0.id }).joined()
            if previousSignature != newSignature {
                state.statusBannerDismissed = false
            }
            state.serviceStatus = status
            state.statusLoading = false
            state.statusError = nil
        } catch {
            state.statusLoading = false
            state.statusError = stringsFor(state.settings.languageCode)[S.statusUnavailable]
        }
    }

    func dismissStatusBanner() {
        state.statusBannerDismissed = true
    }

    // MARK: - Annual heatmap

    func loadAnnualHeatmap(force: Bool = false) {
        guard let token = activeSessionToken,
              let currency = state.dashboard?.primaryCurrency else { return }
        let year = LocalDay.today().year
        if !force, let current = state.annualHeatmap, current.year == year, current.currency == currency {
            return
        }
        if state.annualHeatmapLoading { return }
        state.annualHeatmapLoading = true
        state.annualHeatmapError = nil
        Task {
            do {
                let heatmap = try await repository.loadAnnualCostHeatmap(token: token, currency: currency, year: year)
                state.annualHeatmap = heatmap
                state.annualHeatmapLoading = false
                state.annualHeatmapError = nil
            } catch {
                state.annualHeatmapLoading = false
                state.annualHeatmapError = stringsFor(state.settings.languageCode)[S.heatmapLoadFailed]
            }
        }
    }

    // MARK: - Updates

    func checkForUpdates(manual: Bool) {
        if state.updateChecking { return }
        state.updateChecking = true
        state.updateMessage = nil
        Task {
            do {
                let update = try await updateChecker.latestUpdate(currentVersion: AppInfo.version)
                let strings = stringsFor(state.settings.languageCode)
                state.updateChecking = false
                state.updateInfo = update
                state.updateMessage = (manual && update == nil) ? strings[S.upToDate] : nil
            } catch {
                state.updateChecking = false
                if manual {
                    state.updateMessage = stringsFor(state.settings.languageCode)[S.updateCheckFailed]
                }
            }
        }
    }

    func dismissUpdatePrompt() {
        state.updateInfo = nil
    }

    // MARK: - Custom font

    func importCustomFont(from url: URL) {
        guard !state.fontImporting else { return }
        let strings = stringsFor(state.settings.languageCode)
        state.fontImporting = true
        state.fontMessage = nil
        Task {
            let fileName = await Self.copyFontFile(from: url)
            if let fileName = fileName {
                settingsStore.setCustomFontFileName(fileName)
                state.fontMessage = strings[S.fontImported]
            } else {
                state.fontMessage = strings[S.fontImportFailed]
            }
            state.fontImporting = false
        }
    }

    func resetCustomFont() {
        Task {
            FontRegistry.removeAllFontFiles()
            resolvedFontFileName = nil
            settingsStore.setCustomFontFileName(nil)
            state.customFontName = nil
            state.fontMessage = nil
        }
    }

    nonisolated private static func copyFontFile(from url: URL) async -> String? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        let displayName = url.lastPathComponent
        let ext = displayName.split(separator: ".").last.map { String($0).lowercased() } ?? "ttf"
        guard ["ttf", "otf", "ttc"].contains(ext) else { return nil }

        let manager = FileManager.default
        let directory = FontRegistry.fontsDirectory
        do {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            if let existing = try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
                for file in existing where file.lastPathComponent.hasPrefix("custom_font.") {
                    FontRegistry.unregisterFont(at: file)
                    try? manager.removeItem(at: file)
                }
            }
            let target = directory.appendingPathComponent("custom_font.\(ext)")
            try manager.copyItem(at: url, to: target)
            let attributes = try manager.attributesOfItem(atPath: target.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            guard size > 0 else {
                try? manager.removeItem(at: target)
                return nil
            }
            guard FontRegistry.registerFont(at: target) != nil else {
                try? manager.removeItem(at: target)
                return nil
            }
            return target.lastPathComponent
        } catch {
            return nil
        }
    }

    // MARK: - Lifecycle

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            settingsStore.reload()
            refreshNotificationPermission()
        case .background:
            BackgroundRefresh.schedule(intervalSeconds: state.settings.refreshIntervalSeconds)
        default:
            break
        }
    }
}
