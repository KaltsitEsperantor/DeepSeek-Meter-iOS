import Foundation
import BackgroundTasks

/// Schedules periodic background refreshes with `BGAppRefreshTask`.
///
/// iOS decides the exact execution time; `earliestBeginDate` uses the same
/// minimum of 15 minutes that the Android WorkManager scheduler uses.
enum BackgroundRefresh {
    static let taskIdentifier = "com.deepseek.meter.refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(task: refreshTask)
        }
    }

    static func schedule(intervalSeconds: Int) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
        guard intervalSeconds > 0 else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(max(15 * 60, intervalSeconds)))
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Background refresh is best-effort; foreground refresh still works.
        }
    }

    private static func handle(task: BGAppRefreshTask) {
        let settings = SettingsStore.load(from: .standard)
        schedule(intervalSeconds: settings.refreshIntervalSeconds)

        let work = Task { () -> Bool in
            guard settings.refreshIntervalSeconds > 0, let token = TokenStore.read() else {
                return true
            }
            do {
                let snapshot = try await DashboardRepository().loadDashboard(token: token)
                await evaluateAlerts(snapshot: snapshot)
                return true
            } catch let error as ApiError where error.isSessionExpired {
                TokenStore.clear()
                return true
            } catch {
                return false
            }
        }

        task.expirationHandler = {
            work.cancel()
        }
        Task {
            let success = await work.value
            task.setTaskCompleted(success: success)
        }
    }

    @MainActor
    private static func evaluateAlerts(snapshot: DashboardSnapshot) async {
        let store = SettingsStore()
        let coordinator = NotificationCoordinator(settingsStore: store)
        await coordinator.evaluate(snapshot: snapshot, settings: store.settings)
    }
}
