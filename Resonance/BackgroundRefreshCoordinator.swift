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
        guard !ListeningStore.usesSyntheticHealthData else { return }
        guard HKHealthStore.isHealthDataAvailable(), defaults.bool(forKey: "healthRequestShown") else { return }

        if observerQuery == nil {
            let query = HKObserverQuery(sampleType: exposureType, predicate: nil) { [weak self] _, completionHandler, error in
                guard error == nil, let self else {
                    completionHandler()
                    return
                }
                Task { @MainActor in
                    defer { completionHandler() }
                    await self.handleHealthObserverDelivery()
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

    private func handleHealthObserverDelivery() async {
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
        let ownsSync = activeSyncTask == nil
        let worker = backgroundSyncTask(reason: "bg-app-refresh")
        var completed = false
        let complete: @MainActor @Sendable (Bool) -> Void = { success in
            guard !completed else { return }
            completed = true
            task.expirationHandler = nil
            task.setTaskCompleted(success: success)
        }
        task.expirationHandler = {
            // An app intent or HealthKit delivery may already own the shared sync.
            if ownsSync { worker.cancel() }
            Task { @MainActor in complete(false) }
        }
        let success = await worker.value
        complete(success && !worker.isCancelled)
    }

    @discardableResult
    func performBackgroundSync(reason: String) async -> Bool {
        await backgroundSyncTask(reason: reason).value
    }

    private func backgroundSyncTask(reason: String) -> Task<Bool, Never> {
        if let existing = activeSyncTask { return existing }
        let task = Task { @MainActor [weak self] () -> Bool in
            guard let self else { return false }
            defer { self.activeSyncTask = nil }
            guard !Task.isCancelled else { return false }
            return await self.executeBackgroundSync(reason: reason)
        }
        activeSyncTask = task
        return task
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
        let briefings = ListeningBriefingCenter.shared
        let generation = briefings.syncGeneration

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

            let worker = Task.detached(priority: .utility) { () -> (ListeningSampleIndex, [Headphones], ResonanceWidgetSnapshot?) in
                let applied = ListeningStore.applyStoredPreferences(
                    index: library.sampleIndex,
                    headphones: library.headphones,
                    excludedIDs: excludedIDs,
                    overrides: overrides
                )
                guard !applied.index.samples.isEmpty else { return (applied.index, applied.headphones, nil) }
                let report = ListeningReport.analyze(
                    applied.index,
                    range: .all,
                    device: "all",
                    today: now,
                    calendar: calendar
                ).report
                guard report.seconds > 0, !Task.isCancelled else { return (applied.index, applied.headphones, nil) }
                let snap = ResonanceWidgetSnapshot.make(
                    report: report,
                    samples: applied.index.samples,
                    headphones: applied.headphones,
                    breakdown: ListeningDayBreakdown.make(for: now, index: applied.index, calendar: calendar),
                    today: now,
                    calendar: calendar,
                    themeColorRaw: themeRaw
                )
                return (applied.index, applied.headphones, snap)
            }
            let (filteredIndex, filteredHeadphones, widgetSnapshot) = await withTaskCancellationHandler {
                await worker.value
            } onCancel: { worker.cancel() }

            guard !Task.isCancelled, defaults.bool(forKey: "healthRequestShown"),
                  excludedIDs == Set(defaults.stringArray(forKey: ListeningStore.excludedIDsKey) ?? []),
                  overrides == ListeningStore.loadStoredOverrides(from: defaults) else { return false }

            if let widgetSnapshot {
                ResonanceWidgetBridge.save(widgetSnapshot)
                ResonanceAppShortcuts.updateAppShortcutParameters()
            } else {
                LocalLaunchCache.shared.replace(with: nil)
                ResonanceWidgetBridge.clear()
            }
            WidgetCenter.shared.reloadAllTimelines()

            if generation == briefings.syncGeneration {
                let sync = briefings.scheduleSync(index: filteredIndex, headphones: filteredHeadphones, calendar: calendar)
                await withTaskCancellationHandler { await sync.value } onCancel: { sync.cancel() }
            }

            guard !Task.isCancelled else { return false }
            lastBackgroundSyncAt = .now
            return true
        } catch is CancellationError {
            return false
        } catch let hkError as HKError where hkError.code == .errorNoData {
            guard !Task.isCancelled, defaults.bool(forKey: "healthRequestShown"),
                  excludedIDs == Set(defaults.stringArray(forKey: ListeningStore.excludedIDsKey) ?? []),
                  overrides == ListeningStore.loadStoredOverrides(from: defaults) else { return false }
            LocalLaunchCache.shared.replace(with: nil)
            ResonanceWidgetBridge.clear()
            WidgetCenter.shared.reloadAllTimelines()
            if generation == briefings.syncGeneration {
                let sync = briefings.scheduleSync(index: ListeningSampleIndex([]), headphones: [], calendar: calendar)
                await withTaskCancellationHandler { await sync.value } onCancel: { sync.cancel() }
            }
            return !Task.isCancelled
        } catch let hkError as HKError where hkError.code == .errorDatabaseInaccessible {
            // Device locked mid-read; leave last valid snapshot untouched.
            return true
        } catch {
            return false
        }
    }
}
