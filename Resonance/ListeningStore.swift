import Foundation
import HealthKit
import Observation
import UIKit

@Observable
@MainActor final class ListeningStore {
    static let excludedIDsKey = "excludedHeadphoneIDs"
    private static let excludedCatalogKey = "excludedHeadphoneCatalog", overridesKey = "headphoneIdentityOverrides"

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private let type = HKQuantityType(.headphoneAudioExposure)
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var sourceRestored = false
    @ObservationIgnored private var hasLoadedLiveLibrary = false
    @ObservationIgnored private var sourceGeneration = 0
    @ObservationIgnored private var healthRead: Task<ListeningLibrary?, Error>?
    @ObservationIgnored private var filterTask: Task<Void, Never>?
    @ObservationIgnored private var filterGeneration = 0
    @ObservationIgnored private var lastAttempt: Date?
    @ObservationIgnored private var deferredRefreshUntilUnlock = false
    @ObservationIgnored private var observerToken: NSObjectProtocol?
    @ObservationIgnored private var observerDebounceTask: Task<Void, Never>?
    @ObservationIgnored private var reportCalendar = Calendar.current
    @ObservationIgnored private var reportDate = Date.now
    @ObservationIgnored private var rawIndex = ListeningSampleIndex([])
    private var rawSamples: [ListeningSample] { rawIndex.samples }
    @ObservationIgnored private var rawHeadphones: [Headphones] = []
    @ObservationIgnored private var rawDeviceSeconds: [String: Double] = [:]
    @ObservationIgnored private var excludedCatalog: [String: Headphones] = [:]
    #if DEBUG && targetEnvironment(simulator)
    static let simulatesPassiveRead = ProcessInfo.processInfo.arguments.contains("-ResonanceUITestPassiveHealthRead")
    #else
    static let simulatesPassiveRead = false
    #endif
    #if targetEnvironment(simulator)
    static let usesSyntheticHealthData = simulatesPassiveRead || ProcessInfo.processInfo.arguments.contains("-ResonanceUITestSeed")
    #else
    static let usesSyntheticHealthData = false
    #endif

    private(set) var sampleIndex = ListeningSampleIndex([])
    var samples: [ListeningSample] { sampleIndex.samples }
    private(set) var headphones: [Headphones] = []
    private(set) var managedHeadphones: [Headphones] = []
    private(set) var managedDeviceSeconds: [String: Double] = [:]
    private(set) var excludedDeviceIDs: Set<String> = []
    private(set) var excludedHeadphones: [Headphones] = []
    private(set) var deviceOverrides: [String: HeadphoneCatalog.IdentityOverride] = [:]
    private(set) var cachedLaunch: CachedLaunchSnapshot?
    private(set) var isRestoringLaunchCache = false
    private(set) var isAwaitingInitialLiveRead = false
    private(set) var isFilteringSamples = false
    private(set) var hasRawSamples = false
    private(set) var isLoading = false
    private(set) var error: String?
    private(set) var lastRead: Date?
    private(set) var earliestSampleDate: Date?
    private(set) var latestSampleDate: Date?
    private(set) var totalSampleCount = 0
    private(set) var didRequest = false
    private(set) var authRequestStatus: HKAuthorizationRequestStatus = .unknown
    var range: ListeningRange = .all
    private(set) var revision = 0
    var selectedDevice = "all"

    var healthAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var allHeadphonesExcluded: Bool {
        !isLoading && !isRestoringLaunchCache && !isAwaitingInitialLiveRead && !isFilteringSamples
            && hasRawSamples && samples.isEmpty && headphones.isEmpty && !excludedDeviceIDs.isEmpty
    }
    var hasDisplayableData: Bool { hasRawSamples || !samples.isEmpty || cachedLaunch != nil }
    var needsHealthAuthPrompt: Bool { authRequestStatus == .shouldRequest || (!didRequest && !hasDisplayableData) }

    init() {
        let requested = defaults.bool(forKey: "healthRequestShown")
        if requested { recordHealthAuthorizationRequest() }
        if let saved = defaults.object(forKey: "defaultListeningRange") as? Int, let parsed = ListeningRange(rawValue: saved), parsed != .custom { range = parsed }
        if !Self.usesSyntheticHealthData {
            if let savedIDs = defaults.stringArray(forKey: Self.excludedIDsKey) { excludedDeviceIDs = Set(savedIDs) }
            excludedCatalog = decodeDefaults([String: Headphones].self, key: Self.excludedCatalogKey) ?? [:]
            deviceOverrides = decodeDefaults([String: HeadphoneCatalog.IdentityOverride].self, key: Self.overridesKey) ?? [:]
            excludedHeadphones = resolvedExcludedHeadphones()
        }
        managedHeadphones = excludedHeadphones
        if requested && !Self.usesSyntheticHealthData {
            isRestoringLaunchCache = true
            isAwaitingInitialLiveRead = true
        }
    }

    private func isCurrent(_ generation: Int) -> Bool { generation == sourceGeneration && !Task.isCancelled }
    private func decodeDefaults<T: Decodable>(_ type: T.Type, key: String) -> T? { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) } }
    private func persistJSON<T: Encodable>(_ value: T, isEmpty: Bool, key: String) {
        guard !Self.usesSyntheticHealthData else { return }
        if isEmpty { defaults.removeObject(forKey: key) }
        else if let encoded = try? JSONEncoder().encode(value) { defaults.set(encoded, forKey: key) }
    }
    private func clearLaunchCache() {
        cachedLaunch = nil
        if !Self.usesSyntheticHealthData { LocalLaunchCache.shared.replace(with: nil) }
    }

    func persistLaunchCache(
        report: ListeningReport, deviceTotals: [String: Double], headphones: [Headphones],
        todayDetail: CachedTodayDetail?, range: ListeningRange, day: Date, calendar: Calendar
    ) {
        guard !Self.usesSyntheticHealthData, !isFilteringSamples, range != .custom else { return }
        let preferred = (defaults.object(forKey: "defaultListeningRange") as? Int).flatMap(ListeningRange.init(rawValue:)) ?? .all
        guard range == preferred else { return }
        guard report.hasListeningData else { clearLaunchCache(); return }
        let snapshot = CachedLaunchSnapshot(
            schemaVersion: CachedLaunchSnapshot.currentSchemaVersion, rangeRawValue: range.rawValue,
            dayTimestamp: calendar.startOfDay(for: day).timeIntervalSince1970,
            timeZoneIdentifier: calendar.timeZone.identifier, calendarIdentifier: String(describing: calendar.identifier),
            excludedDeviceIDs: excludedDeviceIDs.sorted(), report: report, headphones: headphones,
            deviceTotals: deviceTotals, todayDetail: todayDetail, savedAt: .now
        )
        LocalLaunchCache.shared.replace(with: snapshot)
    }

    func isHeadphoneExcluded(_ id: String) -> Bool { excludedDeviceIDs.contains(id) }
    func override(for deviceID: String) -> HeadphoneCatalog.IdentityOverride? { deviceOverrides[deviceID] }
    func setHeadphoneOverride(_ override: HeadphoneCatalog.IdentityOverride?, for deviceID: String) {
        let resolved = (override?.isEmpty == false) ? override : nil
        guard deviceOverrides[deviceID] != resolved else { return }
        deviceOverrides[deviceID] = resolved
        persistJSON(deviceOverrides, isEmpty: deviceOverrides.isEmpty, key: Self.overridesKey)
        rebuildFilteredLibrary(clearCache: true)
    }
    func setHeadphoneIncluded(_ headphone: Headphones, included: Bool) {
        if included { restoreHeadphone(id: headphone.id) } else { excludeHeadphone(headphone) }
    }
    func excludeHeadphone(_ headphone: Headphones) {
        guard excludedDeviceIDs.insert(headphone.id).inserted else { return }
        excludedCatalog[headphone.id] = headphone
        commitExclusionChange()
    }
    func restoreHeadphone(id: String) {
        guard excludedDeviceIDs.remove(id) != nil else { return }
        excludedCatalog.removeValue(forKey: id)
        commitExclusionChange()
    }
    func restoreAllExcludedHeadphones() {
        guard !excludedDeviceIDs.isEmpty else { return }
        excludedDeviceIDs.removeAll()
        excludedCatalog.removeAll()
        commitExclusionChange()
    }

    private func commitExclusionChange() {
        persistExclusions()
        let needsLiveReload = !hasRawSamples && didRequest && !Self.usesSyntheticHealthData
        if needsLiveReload { isAwaitingInitialLiveRead = true }
        rebuildFilteredLibrary(clearCache: true)
        if needsLiveReload && !isLoading {
            Task {
                await refresh()
                isAwaitingInitialLiveRead = false
            }
        }
    }

    private func persistExclusions() {
        guard !Self.usesSyntheticHealthData else { return }
        let sortedIDs = excludedDeviceIDs.sorted()
        if sortedIDs.isEmpty {
            defaults.removeObject(forKey: Self.excludedIDsKey)
            defaults.removeObject(forKey: Self.excludedCatalogKey)
        } else {
            defaults.set(sortedIDs, forKey: Self.excludedIDsKey)
            excludedCatalog = excludedCatalog.filter { excludedDeviceIDs.contains($0.key) }
            persistJSON(excludedCatalog, isEmpty: false, key: Self.excludedCatalogKey)
        }
    }

    private static func compareByName(_ lhs: Headphones, _ rhs: Headphones) -> Bool {
        lhs.localizedName != rhs.localizedName ? lhs.localizedName.localizedStandardCompare(rhs.localizedName) == .orderedAscending : lhs.id < rhs.id
    }
    private func resolvedExcludedHeadphones() -> [Headphones] {
        let rawByID = Dictionary(uniqueKeysWithValues: rawHeadphones.map { ($0.id, $0) })
        return excludedDeviceIDs.map { id in
            rawByID[id] ?? excludedCatalog[id] ?? Headphones(id: id, name: id == "unknown" ? L10n.tr("common.unknown_headphone") : id, visualKind: id == "unknown" ? .unknown : .studioOverEar)
        }.sorted(by: Self.compareByName)
    }
    private func restoreSettingsForRecognizedHeadphones() {
        let storedIDs = excludedDeviceIDs.union(deviceOverrides.keys)
        guard !storedIDs.isEmpty else { return }
        let liveByID = Dictionary(uniqueKeysWithValues: rawHeadphones.map { ($0.id, $0) })
        var exclusionsChanged = false, overridesChanged = false
        for storedID in storedIDs.sorted() where liveByID[storedID] == nil {
            guard let id = HeadphoneCatalog.updatedArtworkDeviceID(for: storedID), let headphone = liveByID[id] else { continue }
            if excludedDeviceIDs.remove(storedID) != nil {
                excludedDeviceIDs.insert(id)
                excludedCatalog.removeValue(forKey: storedID)
                excludedCatalog[id] = headphone
                exclusionsChanged = true
            }
            if let override = deviceOverrides.removeValue(forKey: storedID) {
                deviceOverrides[id] = deviceOverrides[id] ?? override
                overridesChanged = true
            }
        }
        if exclusionsChanged { persistExclusions() }
        if overridesChanged { persistJSON(deviceOverrides, isEmpty: deviceOverrides.isEmpty, key: Self.overridesKey) }
    }
    private func resolvedManagedHeadphones(base: [Headphones], secondsMap: [String: Double]) -> [Headphones] {
        var byID = Dictionary(uniqueKeysWithValues: excludedHeadphones.map { ($0.id, $0) })
        for hp in base { byID[hp.id] = hp }
        return byID.values.sorted {
            let ls = secondsMap[$0.id] ?? 0, rs = secondsMap[$1.id] ?? 0
            return ls != rs ? ls > rs : Self.compareByName($0, $1)
        }
    }

    static func loadStoredOverrides(from defaults: UserDefaults = .standard) -> [String: HeadphoneCatalog.IdentityOverride] {
        defaults.data(forKey: overridesKey).flatMap { try? JSONDecoder().decode([String: HeadphoneCatalog.IdentityOverride].self, from: $0) } ?? [:]
    }

    nonisolated static func applyStoredPreferences(
        index: ListeningSampleIndex,
        headphones: [Headphones],
        excludedIDs: Set<String>,
        overrides: [String: HeadphoneCatalog.IdentityOverride]
    ) -> (index: ListeningSampleIndex, headphones: [Headphones]) {
        let resolvedHeadphones = headphones.map { HeadphoneCatalog.applying(overrides[$0.id], to: $0) }
        let overriddenNames: [String: String] = overrides.isEmpty ? [:] : Dictionary(
            uniqueKeysWithValues: resolvedHeadphones.compactMap { overrides[$0.id] != nil ? ($0.id, $0.name) : nil }
        )
        let filteredHeadphones = excludedIDs.isEmpty ? resolvedHeadphones : resolvedHeadphones.filter { !excludedIDs.contains($0.id) }
        guard !excludedIDs.isEmpty || !overriddenNames.isEmpty else { return (index, filteredHeadphones) }
        let filtered = filterSamples(index.samples, excluding: excludedIDs, overriddenNames: overriddenNames)
        return (ListeningSampleIndex(filtered), filteredHeadphones)
    }

    nonisolated private static func filterSamples(
        _ raw: [ListeningSample], excluding excluded: Set<String>, overriddenNames: [String: String], cancellable: Bool = false
    ) -> [ListeningSample] {
        guard !excluded.isEmpty || !overriddenNames.isEmpty else { return raw }
        var filtered: [ListeningSample] = []
        filtered.reserveCapacity(raw.count)
        for (offset, sample) in raw.enumerated() {
            if cancellable, offset.isMultiple(of: 1024), Task.isCancelled { return [] }
            guard !excluded.contains(sample.device) else { continue }
            if let newName = overriddenNames[sample.device], newName != sample.name {
                filtered.append(ListeningSample(start: sample.start, end: sample.end, decibels: sample.decibels, device: sample.device, name: newName))
            } else {
                filtered.append(sample)
            }
        }
        return filtered
    }

    @concurrent private static func filteredIndex(_ raw: [ListeningSample], excluding excluded: Set<String>, overriddenNames: [String: String]) async -> ListeningSampleIndex {
        ListeningSampleIndex(filterSamples(raw, excluding: excluded, overriddenNames: overriddenNames, cancellable: true))
    }

    private func finishFiltering(_ index: ListeningSampleIndex) {
        sampleIndex = index
        let filtered = index.samples
        isFilteringSamples = false
        if filtered.isEmpty && hasLoadedLiveLibrary {
            // Reconcile pending briefings even when the empty state bypasses report generation.
            ListeningBriefingCenter.shared.scheduleSync(index: index, headphones: [])
        }
        revision += 1
    }

    private func rebuildFilteredLibrary(clearCache: Bool) {
        let excluded = excludedDeviceIDs, overrides = deviceOverrides, currentRawSamples = rawSamples
        let currentRawHeadphones = rawHeadphones.map { HeadphoneCatalog.applying(overrides[$0.id], to: $0) }
        let overriddenNames: [String: String] = overrides.isEmpty ? [:] : Dictionary(
            uniqueKeysWithValues: currentRawHeadphones.compactMap { overrides[$0.id] != nil ? ($0.id, $0.name) : nil }
        )

        var catalogUpdated = false
        for hp in currentRawHeadphones where excluded.contains(hp.id) && excludedCatalog[hp.id] != hp {
            excludedCatalog[hp.id] = hp
            catalogUpdated = true
        }
        if catalogUpdated { persistExclusions() }

        let filteredHeadphones = excluded.isEmpty ? currentRawHeadphones : currentRawHeadphones.filter { !excluded.contains($0.id) }
        if selectedDevice != "all", !filteredHeadphones.contains(where: { $0.id == selectedDevice }) { selectedDevice = "all" }
        headphones = filteredHeadphones
        excludedHeadphones = resolvedExcludedHeadphones()
        managedDeviceSeconds = rawDeviceSeconds
        managedHeadphones = resolvedManagedHeadphones(base: currentRawHeadphones, secondsMap: rawDeviceSeconds)
        HardwareRenderCache.shared.prewarm(headphones: currentRawHeadphones)
        // Disk can hold a snapshot saved during this session even if no launch snapshot was loaded.
        if clearCache || currentRawSamples.isEmpty || filteredHeadphones.isEmpty { clearLaunchCache() }

        filterTask?.cancel()
        filterGeneration += 1
        let expectedGen = filterGeneration
        if excluded.isEmpty && overriddenNames.isEmpty {
            finishFiltering(rawIndex)
            return
        }
        if filteredHeadphones.isEmpty {
            finishFiltering(ListeningSampleIndex([]))
            return
        }
        if currentRawSamples.count <= 4000 {
            finishFiltering(ListeningSampleIndex(Self.filterSamples(currentRawSamples, excluding: excluded, overriddenNames: overriddenNames)))
            return
        }
        isFilteringSamples = true
        filterTask = Task(priority: .userInitiated) { [weak self] in
            let index = await Self.filteredIndex(currentRawSamples, excluding: excluded, overriddenNames: overriddenNames)
            guard let self, !Task.isCancelled, self.filterGeneration == expectedGen else { return }
            self.finishFiltering(index)
        }
    }

    func restoreSource() async {
        guard !sourceRestored else { return }
        sourceRestored = true
        defer { isAwaitingInitialLiveRead = false }
        defaults.removeObject(forKey: "prefersListeningDemo")
        #if DEBUG && targetEnvironment(simulator)
        if Self.simulatesPassiveRead {
            isRestoringLaunchCache = false
            isAwaitingInitialLiveRead = false
            isLoading = true
            defer { isLoading = false }
            try? await Task.sleep(for: .seconds(8))
            return
        }
        #endif
        #if targetEnvironment(simulator)
        if Self.usesSyntheticHealthData {
            (isRestoringLaunchCache, isAwaitingInitialLiveRead, didRequest, authRequestStatus, cachedLaunch) = (false, false, true, .unnecessary, nil)
            apply(.simulatorFixture(calendar: .current, now: .now))
            return
        }
        #endif
        if isRestoringLaunchCache {
            let targetRange = range, sortedExcluded = excludedDeviceIDs.sorted(), cal = Calendar.current, initialDay = cal.startOfDay(for: .now)
            let loaded = await Task.detached(priority: .userInitiated) { () -> CachedLaunchSnapshot? in
                guard let cached = LocalLaunchCache.shared.load(), cached.report.seconds > 0,
                      cached.isCompatible(range: targetRange, day: initialDay, calendar: cal, excludedDeviceIDs: sortedExcluded) else { return nil }
                return cached
            }.value
            if let loaded, rawSamples.isEmpty {
                (cachedLaunch, headphones, managedDeviceSeconds, lastRead) = (loaded, loaded.headphones, loaded.deviceTotals, loaded.savedAt)
                managedHeadphones = resolvedManagedHeadphones(base: loaded.headphones, secondsMap: loaded.deviceTotals)
                HardwareRenderCache.shared.prewarm(headphones: loaded.headphones)
            }
            isRestoringLaunchCache = false
        }
        await checkAuthorizationRequestStatus()
        if authRequestStatus == .unknown { didRequest = defaults.bool(forKey: "healthRequestShown") }
        if didRequest {
            startObservingHealthChangesIfAuthorized()
            await refresh()
        }
    }

    func checkAuthorizationRequestStatus() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            authRequestStatus = .unknown
            return
        }
        guard let status = try? await store.statusForAuthorizationRequest(toShare: [], read: [type]) else { return }
        authRequestStatus = status
        if status == .unnecessary {
            recordHealthAuthorizationRequest()
        } else if status == .shouldRequest {
            didRequest = false
            stopObservingHealthChanges()
            defaults.removeObject(forKey: "healthRequestShown")
            clearLaunchCache()
        }
    }

    private func recordHealthAuthorizationRequest() {
        didRequest = true
        defaults.set(true, forKey: "healthRequestShown")
    }

    func request() async {
        guard !Self.usesSyntheticHealthData, !isLoading else { return }
        guard HKHealthStore.isHealthDataAvailable() else {
            error = L10n.tr("error.health_unavailable")
            return
        }
        sourceRestored = true
        let generation = sourceGeneration
        isLoading = true
        error = nil
        defer { if generation == sourceGeneration { isLoading = false } }
        do {
            try await store.requestAuthorization(toShare: [], read: [type])
            guard isCurrent(generation) else { return }
            recordHealthAuthorizationRequest()
            authRequestStatus = .unnecessary
            startObservingHealthChangesIfAuthorized()
            await load(generation: generation)
        } catch {
            if isCurrent(generation) { self.error = L10n.tr("error.auth_failed") }
        }
    }

    func refreshWhenActive() async {
        guard sourceRestored, !Self.usesSyntheticHealthData else { return }
        let calendar = Calendar.current, now = Date.now
        if calendar != reportCalendar || !calendar.isDate(reportDate, inSameDayAs: now) {
            reportDate = now
            reportCalendar = calendar
            revision += 1
        }
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        let minInterval: TimeInterval = (error != nil || deferredRefreshUntilUnlock || !hasRawSamples) ? 1 : 60
        guard lastAttempt.map({ now.timeIntervalSince($0) >= minInterval || now < $0 }) ?? true else { return }
        deferredRefreshUntilUnlock = false
        if !hasRawSamples { await checkAuthorizationRequestStatus() }
        await refresh()
    }

    func refreshWhenProtectedDataAvailable() async {
        guard sourceRestored, didRequest, !Self.usesSyntheticHealthData, deferredRefreshUntilUnlock || error != nil || !hasLoadedLiveLibrary else { return }
        deferredRefreshUntilUnlock = false
        await refresh()
    }
    func refresh() async {
        guard didRequest, !Self.usesSyntheticHealthData, !isLoading, HKHealthStore.isHealthDataAvailable() else { return }
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        let generation = sourceGeneration
        isLoading = true
        defer { if generation == sourceGeneration { isLoading = false } }
        await load(generation: generation, allowTransientRetry: true)
    }
    func pullToRefresh() async {
        let start = ContinuousClock.now
        if isLoading, let activeRead = healthRead { _ = try? await activeRead.value } else { await refresh() }
        let elapsed = start.duration(to: .now)
        if elapsed < .milliseconds(500) { try? await Task.sleep(for: .milliseconds(500) - elapsed) }
        if !Task.isCancelled { TactileEngine.shared.faderDetent() }
    }
    func startObservingHealthChangesIfAuthorized() {
        guard didRequest, !Self.usesSyntheticHealthData, HKHealthStore.isHealthDataAvailable() else { return }
        BackgroundRefreshCoordinator.shared.activateHealthDeliveryIfAuthorized()
        guard observerToken == nil else { return }
        observerToken = NotificationCenter.default.addObserver(
            forName: .resonanceHealthStoreDidDeliverUpdate,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.observerDebounceTask?.cancel()
                self.observerDebounceTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(1200))
                    guard !Task.isCancelled, let self, self.sourceRestored, self.didRequest, !self.isLoading else { return }
                    await self.refresh()
                }
            }
        }
    }
    func stopObservingHealthChanges() {
        observerDebounceTask?.cancel()
        observerDebounceTask = nil
        if let token = observerToken {
            NotificationCenter.default.removeObserver(token)
            observerToken = nil
        }
        BackgroundRefreshCoordinator.shared.deactivateHealthDelivery()
    }

    private func load(generation: Int, allowTransientRetry: Bool = true) async {
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        if error != nil { error = nil }
        lastAttempt = .now
        let prevSamples = hasLoadedLiveLibrary ? rawSamples : nil, prevHeadphones = hasLoadedLiveLibrary ? rawHeadphones : nil
        let read = Task { try await ListeningLibrary.read(from: store, type: type, previousSamples: prevSamples, previousHeadphones: prevHeadphones) }
        healthRead = read
        defer { if sourceGeneration == generation { healthRead = nil } }
        do {
            let library = try await withTaskCancellationHandler { try await read.value } onCancel: { read.cancel() }
            guard isCurrent(generation) else { return }
            completeLiveRead(library)
        } catch is CancellationError {
            return
        } catch let hkError as HKError {
            guard isCurrent(generation) else { return }
            if hkError.code == .errorNoData {
                completeLiveRead(ListeningLibrary(samples: []))
                return
            }
            if hkError.code == .errorDatabaseInaccessible {
                if !UIApplication.shared.isProtectedDataAvailable {
                    deferredRefreshUntilUnlock = true
                    return
                }
                if allowTransientRetry {
                    try? await Task.sleep(for: .milliseconds(700))
                    if isCurrent(generation) { await load(generation: generation, allowTransientRetry: false) }
                    return
                }
            }
            error = L10n.tr("error.read_locked")
        } catch {
            if isCurrent(generation) { self.error = L10n.tr("error.read_locked") }
        }
    }

    private func completeLiveRead(_ library: ListeningLibrary?) {
        hasLoadedLiveLibrary = true
        deferredRefreshUntilUnlock = false
        if let library { apply(library) } else { lastRead = .now }
        lastAttempt = .now
    }

    private func apply(_ library: ListeningLibrary) {
        (rawIndex, hasRawSamples, rawHeadphones, rawDeviceSeconds) = (library.sampleIndex, !library.samples.isEmpty, library.headphones, library.deviceSeconds)
        (totalSampleCount, earliestSampleDate, latestSampleDate) = (library.samples.count, library.earliestSampleDate, library.latestSampleDate)
        (reportDate, reportCalendar) = (.now, .current)
        lastRead = reportDate
        restoreSettingsForRecognizedHeadphones()
        rebuildFilteredLibrary(clearCache: false)
    }
}

struct ListeningLibrary: Sendable {
    let sampleIndex: ListeningSampleIndex
    var samples: [ListeningSample] { sampleIndex.samples }
    let headphones: [Headphones]
    let deviceSeconds: [String: Double]
    let earliestSampleDate, latestSampleDate: Date?

    private struct DeviceUsage {
        var latest: ListeningSample?
        private var completed = 0.0
        private var active: (start: Date, end: Date)?

        var seconds: Double {
            completed + (active.map { $0.end.timeIntervalSince($0.start) } ?? 0)
        }

        mutating func addInterval(_ sample: ListeningSample) {
            guard sample.end > sample.start else { return }
            if let span = active, sample.start <= span.end {
                if sample.end > span.end { active = (span.start, sample.end) }
            } else {
                if let span = active { completed += span.end.timeIntervalSince(span.start) }
                active = (sample.start, sample.end)
            }
        }

        mutating func record(_ sample: ListeningSample, ordered: Bool) {
            if ordered { addInterval(sample) }
            if let latest, latest.end >= sample.end { return }
            latest = sample
        }
    }

    init(samples: [ListeningSample], catalog: [String: Headphones] = [:]) {
        sampleIndex = ListeningSampleIndex(samples)
        // HealthKit returns chronological rows. Keep just the open union per device.
        let ordered = sampleIndex.isChronological
        var usage: [String: DeviceUsage] = [:]
        var minStart: Date?, maxEnd: Date?
        for sample in samples {
            minStart = minStart.map { min($0, sample.start) } ?? sample.start
            maxEnd = maxEnd.map { max($0, sample.end) } ?? sample.end
            usage[sample.device, default: DeviceUsage()].record(sample, ordered: ordered)
        }
        if !ordered {
            for sample in samples.sorted(by: { $0.start < $1.start }) {
                usage[sample.device, default: DeviceUsage()].addInterval(sample)
            }
        }
        earliestSampleDate = minStart
        latestSampleDate = maxEnd
        deviceSeconds = usage.mapValues(\.seconds)
        headphones = usage.values.compactMap(\.latest).sorted {
            $0.end != $1.end ? $0.end > $1.end : $0.device < $1.device
        }.map { sample in
            catalog[sample.device] ?? Headphones(id: sample.device, name: sample.name, visualKind: sample.device == "unknown" ? .unknown : .studioOverEar)
        }
    }

    @concurrent static func read(from store: HKHealthStore, type: HKQuantityType, previousSamples: [ListeningSample]?, previousHeadphones: [Headphones]?) async throws -> Self? {
        let predicate = HKQuery.predicateForSamples(withStart: nil, end: .now, options: .strictEndDate)
        let rows = try await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)], sortDescriptors: [SortDescriptor(\.startDate)]
        ).result(for: store)
        try Task.checkCancellation()
        let unit = HKUnit.decibelAWeightedSoundPressureLevel()
        var samples: [ListeningSample] = []
        samples.reserveCapacity(rows.count)
        var knownDevices: [HKDevice: Headphones] = [:], knownMeta: [String: Headphones] = [:]
        let unknown = Headphones(id: "unknown", name: L10n.tr("common.unknown_headphone"), modelLabel: L10n.tr("common.unknown_model_sub"), visualKind: .unknown)
        var catalog: [String: Headphones] = [:]
        var lastDevice: HKDevice?, lastHeadphone: Headphones?

        for (offset, row) in rows.enumerated() {
            if offset.isMultiple(of: 1024) { try Task.checkCancellation() }
            let start = row.startDate, end = row.endDate, decibels = row.quantity.doubleValue(for: unit)
            guard ListeningReport.isValid(ListeningSample(start: start, end: end, decibels: decibels, device: "", name: "")) else { continue }
            let device = row.device
            let hp: Headphones
            if let device, device == lastDevice, let lastHeadphone {
                hp = lastHeadphone
            } else {
                hp = resolveRowHeadphone(row, device: device, knownDevices: &knownDevices, knownMeta: &knownMeta, unknown: unknown)
                if hp != lastHeadphone {
                    catalog[hp.id] = catalog[hp.id].map { merge($0, with: hp) } ?? hp
                    lastHeadphone = hp
                }
                lastDevice = device
            }
            samples.append(ListeningSample(start: start, end: end, decibels: decibels, device: hp.id, name: hp.name))
        }
        try Task.checkCancellation()
        // Equal samples imply the same per-device last dates and therefore the same order.
        if let previousSamples, let previousHeadphones, samples == previousSamples,
           catalog.count == previousHeadphones.count,
           previousHeadphones.allSatisfy({ catalog[$0.id] == $0 }) { return nil }
        return Self(samples: samples, catalog: catalog)
    }

    private static func resolveRowHeadphone(_ row: HKQuantitySample, device: HKDevice?, knownDevices: inout [HKDevice: Headphones], knownMeta: inout [String: Headphones], unknown: Headphones) -> Headphones {
        if let device, let cached = knownDevices[device] { return cached }
        let metadata = row.metadata
        let metaName = metadata?[HKMetadataKeyDeviceName] as? String, metaMaker = metadata?[HKMetadataKeyDeviceManufacturerName] as? String
        if let device {
            let hp = HeadphoneCatalog.resolve(
                name: device.name?.isEmpty == false ? device.name : metaName,
                manufacturer: device.manufacturer?.isEmpty == false ? device.manufacturer : metaMaker,
                model: device.model, hardwareVersion: device.hardwareVersion, firmwareVersion: device.firmwareVersion, localIdentifier: device.localIdentifier
            ) ?? unknown
            knownDevices[device] = hp
            return hp
        }
        guard (metaName?.isEmpty == false) || (metaMaker?.isEmpty == false) else { return unknown }
        let key = "\(metaName ?? "")\u{1F}\(metaMaker ?? "")"
        if let cached = knownMeta[key] { return cached }
        let resolved = HeadphoneCatalog.resolve(name: metaName, manufacturer: metaMaker, model: nil, hardwareVersion: nil) ?? unknown
        knownMeta[key] = resolved
        return resolved
    }

    private static func merge(_ old: Headphones, with new: Headphones) -> Headphones {
        Headphones(
            id: old.id, name: old.name, modelLabel: new.modelLabel ?? old.modelLabel, generationKey: new.generationKey ?? old.generationKey,
            modelCode: new.modelCode ?? old.modelCode, bluetoothPID: new.bluetoothPID ?? old.bluetoothPID,
            manufacturer: new.manufacturer ?? old.manufacturer, hardwareVersion: new.hardwareVersion ?? old.hardwareVersion,
            firmwareVersion: new.firmwareVersion ?? old.firmwareVersion, visualKind: old.visualKind == .unknown ? new.visualKind : old.visualKind,
            customAssetName: new.customAssetName ?? old.customAssetName
        )
    }

    #if targetEnvironment(simulator)
    static func simulatorFixture(calendar: Calendar, now: Date) -> Self {
        let base = calendar.startOfDay(for: now)
        let pro2 = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A3048", hardwareVersion: "Device1,8228", firmwareVersion: "7B21")!
        let pro1 = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2084", hardwareVersion: "iProd8,1", firmwareVersion: "6A326")!
        let maxUSBC = HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "A3184", hardwareVersion: "Device1,8223", firmwareVersion: "7A302")!
        let airPods4 = HeadphoneCatalog.resolve(name: "AirPods 4", manufacturer: "Apple Inc.", model: "A3053", hardwareVersion: "Device1,8217", firmwareVersion: "7B19")!

        var examples: [ListeningSample] = []
        func add(_ start: Date, mins: Int, db: Double, dev: Headphones, clampToNow: Bool = true) {
            let end = clampToNow ? min(now, start.addingTimeInterval(Double(mins) * 60)) : start.addingTimeInterval(Double(mins) * 60)
            if start < end { examples.append(ListeningSample(start: start, end: end, decibels: db, device: dev.id, name: dev.name)) }
        }
        for offset in 0..<760 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: base),
                  let day = calendar.ordinality(of: .day, in: .era, for: date), day % 9 != 0, (day / 31 + day % 5) % 6 != 0 else { continue }
            let weekend = [1, 7].contains(calendar.component(.weekday, from: date))
            let startHours: [Int] = weekend ? [10, 15, 20] : [7, 12, 17]
            for slot in startHours.indices {
                let hour = startHours[slot]
                if (slot == 1 && day % 3 != 0) || (slot == 2 && day % 4 == 0) { continue }
                let variation = (day * 47 + slot * 61) % 103, minute = hour * 60 + variation
                guard let start = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date), start < now else { continue }
                let atHome = weekend ? slot != 1 : slot == 1 || day % 6 == 0, chosen = atHome ? maxUSBC : (offset > 460 ? pro1 : pro2)
                let length = atHome ? 40 + variation % 82 : 12 + variation % 26
                let typical = atHome ? 56 + variation % 18 : (chosen.id == pro1.id ? 66 + variation % 17 : 63 + variation % 19)
                add(start, mins: length, db: Double(day % 17 == 0 && slot == 2 ? 88 + variation % 5 : typical), dev: chosen)
                if chosen.id == pro2.id && slot == 0 && day % 2 == 0 {
                    add(start.addingTimeInterval(Double(length + 12) * 60), mins: 8 + variation % 10, db: Double(64 + variation % 12), dev: pro2)
                }
            }
        }
        let hasToday = examples.contains { calendar.isDate($0.start, inSameDayAs: base) }
        if !hasToday {
            for (h, m, mins, db, dev) in [(8, 15, 42, 66.0, pro2), (12, 25, 54, 62.0, maxUSBC), (15, 40, 68, 59.0, maxUSBC), (18, 20, 38, 68.0, pro2), (21, 5, 64, 57.0, maxUSBC)] {
                if let s = calendar.date(bySettingHour: h, minute: m, second: 0, of: base) { add(s, mins: mins, db: db, dev: dev, clampToNow: false) }
            }
        }
        for rareOffset in [6, 19, 44] {
            if let d = calendar.date(byAdding: .day, value: -rareOffset, to: base), let s = calendar.date(bySettingHour: 16, minute: 10, second: 0, of: d) {
                add(s, mins: 7, db: 65, dev: airPods4)
            }
        }
        var catalog: [String: Headphones] = [pro2.id: pro2, pro1.id: pro1, maxUSBC.id: maxUSBC, airPods4.id: airPods4]
        if ProcessInfo.processInfo.arguments.contains("-ResonanceManyDevices") {
            for (idx, spec) in [
                ("AirPods 4 (ANC)", "Apple Inc.", "A3056", 48, 42), ("AirPods (第 3 代)", "Apple Inc.", "A2564", 39, 36),
                ("AirPods (第 2 代)", "Apple Inc.", "A2032", 31, 30), ("Beats Studio Pro", "Beats", "A2924", 27, 45),
                ("Beats Fit Pro", "Beats", "A2576", 22, 28), ("Powerbeats Pro 2", "Beats", "A3157", 18, 34),
                ("WH-1000XM5", "Sony", "YY2954", 15, 40), ("Bose QC Ultra", "Bose", "440108", 12, 32),
                ("MOMENTUM 4", "Sennheiser", "M4AEBT", 9, 25), ("EarPods (USB-C)", "Apple Inc.", "A3046", 5, 18),
            ].enumerated() {
                guard let hp = HeadphoneCatalog.resolve(name: spec.0, manufacturer: spec.1, model: spec.2, hardwareVersion: nil, firmwareVersion: nil) else { continue }
                catalog[hp.id] = hp
                for k in 0..<spec.3 {
                    if let d = calendar.date(byAdding: .day, value: -(3 + k * 7 + (idx * 3) % 5), to: base),
                       let s = calendar.date(bySettingHour: (9 + idx + k) % 14 + 8, minute: (idx * 13 + k * 7) % 55, second: 0, of: d) {
                        add(s, mins: spec.4 + (k % 15), db: Double(64 + (idx + k) % 14), dev: hp)
                    }
                }
            }
        }
        if ProcessInfo.processInfo.arguments.contains("-ResonanceUITestTodayOnlyProfile") {
            examples.removeAll { $0.device == pro2.id }
            if let s = calendar.date(bySettingHour: 8, minute: 15, second: 0, of: base) { add(s, mins: 42, db: 66, dev: pro2, clampToNow: false) }
        }
        return Self(samples: examples, catalog: catalog)
    }
    #endif
}
