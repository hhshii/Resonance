import BackgroundTasks
import Foundation
import HealthKit
import UIKit
import WidgetKit

extension Notification.Name {
    static let resonanceHealthStoreDidDeliverUpdate = Notification.Name("app.fawen.resonance.healthStoreDidDeliverUpdate")
}

@MainActor
final class BackgroundRefreshCoordinator {
    static let shared = BackgroundRefreshCoordinator()
    static let refreshTaskIdentifier = "app.fawen.resonance.refresh"

    private let healthStore = HKHealthStore()
    private let exposureType = HKQuantityType(.headphoneAudioExposure)
    private let defaults = UserDefaults.standard

    private var didInstall = false
    private var observerQuery: HKObserverQuery?
    private var activeSyncTask: Task<Bool, Never>?
    private var lastBackgroundSyncAt: Date?

    private init() {}

    func installOnLaunch() {
        guard !didInstall else { return }
        didInstall = true

        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTaskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                await BackgroundRefreshCoordinator.shared.handleAppRefreshTask(refreshTask)
            }
        }

        if defaults.bool(forKey: "healthRequestShown") {
            activateHealthDeliveryIfAuthorized()
        }
    }

    func activateHealthDeliveryIfAuthorized() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-ResonanceUITestSeed") { return }
        #endif
        guard HKHealthStore.isHealthDataAvailable(), defaults.bool(forKey: "healthRequestShown") else { return }

        if observerQuery == nil {
            let query = HKObserverQuery(sampleType: exposureType, predicate: nil) { [weak self] _, completionHandler, error in
                guard error == nil, let self else {
                    completionHandler()
                    return
                }
                Task { @MainActor in
                    await self.handleHealthObserverDelivery(completionHandler: completionHandler)
                }
            }
            observerQuery = query
            healthStore.execute(query)
        }

        healthStore.enableBackgroundDelivery(for: exposureType, frequency: .hourly) { _, _ in }
        scheduleNextAppRefresh()
    }

    func deactivateHealthDelivery() {
        if let query = observerQuery {
            healthStore.stop(query)
            observerQuery = nil
        }
        if HKHealthStore.isHealthDataAvailable() {
            healthStore.disableBackgroundDelivery(for: exposureType) { _, _ in }
        }
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskIdentifier)
    }

    func scheduleNextAppRefresh(calendar: Calendar = .current) {
        guard HKHealthStore.isHealthDataAvailable(), defaults.bool(forKey: "healthRequestShown") else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = ListeningBriefingPlanner.nextRefreshDate(
            preferences: ListeningBriefingCenter.shared.preferences,
            now: .now,
            calendar: calendar
        )
        try? BGTaskScheduler.shared.submit(request)
    }

    private func handleHealthObserverDelivery(completionHandler: @escaping @Sendable () -> Void) async {
        defer { completionHandler() }

        let isForeground = UIApplication.shared.applicationState == .active
        if isForeground {
            NotificationCenter.default.post(name: .resonanceHealthStoreDidDeliverUpdate, object: nil)
            return
        }

        // Coalesce burst HealthKit observer wakes in background within 90s.
        if let last = lastBackgroundSyncAt, Date.now.timeIntervalSince(last) < 90 {
            return
        }
        _ = await performBackgroundSync(reason: "healthkit-observer")
        scheduleNextAppRefresh()
    }

    private func handleAppRefreshTask(_ task: BGAppRefreshTask) async {
        scheduleNextAppRefresh()
        let worker = Task { @MainActor in
            await self.performBackgroundSync(reason: "bg-app-refresh")
        }
        task.expirationHandler = {
            worker.cancel()
        }
        let success = await worker.value
        task.setTaskCompleted(success: success)
    }

    @discardableResult
    func performBackgroundSync(reason: String) async -> Bool {
        if let existing = activeSyncTask {
            return await existing.value
        }
        let task = Task { @MainActor [weak self] () -> Bool in
            guard let self else { return false }
            return await self.executeBackgroundSync(reason: reason)
        }
        activeSyncTask = task
        let result = await task.value
        activeSyncTask = nil
        return result
    }

    private func executeBackgroundSync(reason: String) async -> Bool {
        _ = reason
        guard HKHealthStore.isHealthDataAvailable(), defaults.bool(forKey: "healthRequestShown") else { return true }

        // HealthKit database is encrypted while locked; preserve existing snapshots and exit cleanly.
        guard UIApplication.shared.isProtectedDataAvailable else { return true }

        let now = Date.now
        let calendar = Calendar.current
        let themeRaw = defaults.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue
        let excludedIDs = Set(defaults.stringArray(forKey: ListeningStore.excludedIDsKey) ?? [])
        let overrides = ListeningStore.loadStoredOverrides(from: defaults)

        do {
            guard let library = try await ListeningLibrary.read(
                from: healthStore,
                type: exposureType,
                previousSamples: nil,
                previousHeadphones: nil
            ) else {
                return true
            }
            guard !Task.isCancelled else { return false }

            let (filteredSamples, filteredHeadphones, widgetSnapshot) = await Task.detached(priority: .utility) { () -> ([ListeningSample], [Headphones], ResonanceWidgetSnapshot?) in
                let applied = ListeningStore.applyStoredPreferences(
                    samples: library.samples,
                    headphones: library.headphones,
                    excludedIDs: excludedIDs,
                    overrides: overrides
                )
                guard !applied.samples.isEmpty else { return (applied.samples, applied.headphones, nil) }
                let report = ListeningReport.analyze(
                    applied.samples,
                    range: .all,
                    device: "all",
                    today: now,
                    calendar: calendar
                ).report
                guard report.seconds > 0, !Task.isCancelled else { return (applied.samples, applied.headphones, nil) }
                let snap = ResonanceWidgetSnapshot.make(
                    report: report,
                    samples: applied.samples,
                    headphones: applied.headphones,
                    today: now,
                    calendar: calendar,
                    themeColorRaw: themeRaw
                )
                return (applied.samples, applied.headphones, snap)
            }.value

            guard !Task.isCancelled else { return false }

            if let widgetSnapshot {
                ResonanceWidgetBridge.save(widgetSnapshot)
                ResonanceAppShortcuts.updateAppShortcutParameters()
            } else {
                ResonanceWidgetBridge.clear()
            }
            WidgetCenter.shared.reloadAllTimelines()

            await ListeningBriefingCenter.shared.syncNow(
                samples: filteredSamples,
                headphones: filteredHeadphones,
                calendar: calendar
            )

            lastBackgroundSyncAt = .now
            return true
        } catch is CancellationError {
            return false
        } catch let hkError as HKError where hkError.code == .errorDatabaseInaccessible {
            // Device locked mid-read; leave last valid snapshot untouched.
            return true
        } catch {
            return false
        }
    }
}
