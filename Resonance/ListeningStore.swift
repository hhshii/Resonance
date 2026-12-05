import Foundation
import HealthKit
import Observation
import UIKit

struct CachedTodayDetail: Codable, Sendable {
    let sessions: Int
    let hourlySeconds: [Double]
    let topDeviceName: String?
    let breakdown: ListeningDayBreakdown?
    var recentPace: TodayPaceComparison? = nil
}

struct CachedLaunchSnapshot: Codable, Sendable {
    static let currentSchemaVersion = 12

    let schemaVersion: Int
    let rangeRawValue: Int
    let dayTimestamp: TimeInterval
    let timeZoneIdentifier: String
    let calendarIdentifier: String
    let excludedDeviceIDs: [String]
    let report: ListeningReport
    let headphones: [Headphones]
    let deviceTotals: [String: Double]
    let todayDetail: CachedTodayDetail?
    let savedAt: Date

    func isCompatible(range: ListeningRange, day: Date, calendar: Calendar, excludedDeviceIDs: [String]) -> Bool {
        guard schemaVersion == Self.currentSchemaVersion else { return false }
        guard rangeRawValue == range.rawValue else { return false }
        guard timeZoneIdentifier == calendar.timeZone.identifier else { return false }
        guard calendarIdentifier == String(describing: calendar.identifier) else { return false }
        guard self.excludedDeviceIDs == excludedDeviceIDs else { return false }
        return calendar.isDate(Date(timeIntervalSince1970: dayTimestamp), inSameDayAs: day)
    }
}

private enum LocalLaunchCache {
    private static var legacyURLs: [URL] {
        guard let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return [] }
        return [
            "resonance_launch_snapshot_v1.json",
            "resonance_launch_snapshot_v2.json",
            "resonance_launch_snapshot_v3.json",
            "resonance_launch_snapshot_v4.json",
            "resonance_launch_snapshot_v5.json",
            "resonance_launch_snapshot_v6.json",
            "resonance_launch_snapshot_v7.json",
            "resonance_launch_snapshot_v8.json",
            "resonance_launch_snapshot_v9.json",
            "resonance_launch_snapshot_v10.json",
            "resonance_launch_snapshot_v11.json"
        ].map { dir.appendingPathComponent($0) }
    }

    private static var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v12.json")
    }

    static func load() -> CachedLaunchSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        guard let decoded = try? JSONDecoder().decode(CachedLaunchSnapshot.self, from: data),
              decoded.schemaVersion == CachedLaunchSnapshot.currentSchemaVersion else {
            return nil
        }
        return decoded
    }

    static func save(_ snapshot: CachedLaunchSnapshot) {
        for legacy in legacyURLs { try? FileManager.default.removeItem(at: legacy) }
        guard let url = fileURL, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(resourceValues)
    }

    static func clear() {
        for legacy in legacyURLs { try? FileManager.default.removeItem(at: legacy) }
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

@Observable
@MainActor final class ListeningStore {
    private static let excludedIDsDefaultsKey = "excludedHeadphoneIDs"
    private static let excludedCatalogDefaultsKey = "excludedHeadphoneCatalog"
    private static let identityOverridesDefaultsKey = "headphoneIdentityOverrides"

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
    @ObservationIgnored private var observerQuery: HKObserverQuery?
    @ObservationIgnored private var observerDebounceTask: Task<Void, Never>?
    @ObservationIgnored private var reportCalendar = Calendar.current
    @ObservationIgnored private var reportDate = Date.now
    @ObservationIgnored private var rawSamples: [ListeningSample] = []
    @ObservationIgnored private var rawHeadphones: [Headphones] = []
    @ObservationIgnored private var rawDeviceSeconds: [String: Double] = [:]
    @ObservationIgnored private var excludedCatalog: [String: Headphones] = [:]

    #if targetEnvironment(simulator)
    @ObservationIgnored private let usesUITestSeed = ProcessInfo.processInfo.arguments.contains("-ResonanceUITestSeed")
    #else
    @ObservationIgnored private let usesUITestSeed = false
    #endif

    private(set) var samples: [ListeningSample] = []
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

    var healthAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    var allHeadphonesExcluded: Bool {
        !isLoading
            && !isRestoringLaunchCache
            && !isAwaitingInitialLiveRead
            && !isFilteringSamples
            && hasRawSamples
            && samples.isEmpty
            && headphones.isEmpty
            && !excludedDeviceIDs.isEmpty
    }

    var hasDisplayableData: Bool {
        hasRawSamples || !samples.isEmpty || cachedLaunch != nil || isRestoringLaunchCache || isAwaitingInitialLiveRead
    }

    var allKnownHeadphones: [Headphones] {
        var seen = Set<String>()
        var combined: [Headphones] = []
        for item in headphones + excludedHeadphones {
            if seen.insert(item.id).inserted {
                combined.append(item)
            }
        }
        return combined
    }

    var needsHealthAuthPrompt: Bool {
        authRequestStatus == .shouldRequest || (!didRequest && !hasDisplayableData)
    }

    init() {
        let requested = defaults.bool(forKey: "healthRequestShown")
        didRequest = requested
        if let savedDefault = defaults.object(forKey: "defaultListeningRange") as? Int,
           let parsed = ListeningRange(rawValue: savedDefault), parsed != .custom {
            range = parsed
        }
        if !usesUITestSeed {
            if let savedIDs = defaults.stringArray(forKey: Self.excludedIDsDefaultsKey) {
                excludedDeviceIDs = Set(savedIDs)
            }
            if let data = defaults.data(forKey: Self.excludedCatalogDefaultsKey),
               let decoded = try? JSONDecoder().decode([String: Headphones].self, from: data) {
                excludedCatalog = decoded
            }
            if let data = defaults.data(forKey: Self.identityOverridesDefaultsKey),
               let decoded = try? JSONDecoder().decode([String: HeadphoneCatalog.IdentityOverride].self, from: data) {
                deviceOverrides = decoded
            }
            excludedHeadphones = resolvedExcludedHeadphones()
        }
        managedHeadphones = excludedHeadphones
        // Defer JSON launch cache decoding off MainActor in restoreSource() to eliminate cold-launch disk I/O.
        if requested && !usesUITestSeed {
            isRestoringLaunchCache = true
            isAwaitingInitialLiveRead = true
        }
    }

    func persistLaunchCache(
        report: ListeningReport,
        deviceTotals: [String: Double],
        headphones: [Headphones],
        todayDetail: CachedTodayDetail?,
        range: ListeningRange,
        day: Date,
        calendar: Calendar
    ) {
        guard !usesUITestSeed, range != .custom, report.seconds > 0 else { return }
        let defaultRaw = defaults.object(forKey: "defaultListeningRange") as? Int
        let preferredRange = defaultRaw.flatMap(ListeningRange.init(rawValue:)) ?? .all
        guard range == preferredRange else { return }
        let snapshot = CachedLaunchSnapshot(
            schemaVersion: CachedLaunchSnapshot.currentSchemaVersion,
            rangeRawValue: range.rawValue,
            dayTimestamp: calendar.startOfDay(for: day).timeIntervalSince1970,
            timeZoneIdentifier: calendar.timeZone.identifier,
            calendarIdentifier: String(describing: calendar.identifier),
            excludedDeviceIDs: excludedDeviceIDs.sorted(),
            report: report,
            headphones: headphones,
            deviceTotals: deviceTotals,
            todayDetail: todayDetail,
            savedAt: .now
        )
        Task.detached(priority: .utility) {
            LocalLaunchCache.save(snapshot)
        }
    }

    func isHeadphoneExcluded(_ id: String) -> Bool {
        excludedDeviceIDs.contains(id)
    }

    func override(for deviceID: String) -> HeadphoneCatalog.IdentityOverride? {
        deviceOverrides[deviceID]
    }

    func setHeadphoneOverride(_ override: HeadphoneCatalog.IdentityOverride?, for deviceID: String) {
        if let override, !override.isEmpty {
            deviceOverrides[deviceID] = override
        } else {
            deviceOverrides.removeValue(forKey: deviceID)
        }
        persistIdentityOverrides()
        rebuildFilteredLibrary(clearCache: true)
    }

    func clearHeadphoneOverride(for deviceID: String) {
        guard deviceOverrides.removeValue(forKey: deviceID) != nil else { return }
        persistIdentityOverrides()
        rebuildFilteredLibrary(clearCache: true)
    }

    private func persistIdentityOverrides() {
        guard !usesUITestSeed else { return }
        if deviceOverrides.isEmpty {
            defaults.removeObject(forKey: Self.identityOverridesDefaultsKey)
        } else if let encoded = try? JSONEncoder().encode(deviceOverrides) {
            defaults.set(encoded, forKey: Self.identityOverridesDefaultsKey)
        }
    }

    func setHeadphoneIncluded(_ headphone: Headphones, included: Bool) {
        if included {
            restoreHeadphone(id: headphone.id)
        } else {
            excludeHeadphone(headphone)
        }
    }

    func excludeHeadphone(_ headphone: Headphones) {
        guard !excludedDeviceIDs.contains(headphone.id) else { return }
        excludedDeviceIDs.insert(headphone.id)
        excludedCatalog[headphone.id] = headphone
        persistExclusions()
        let needsLiveReload = !hasRawSamples && didRequest && !usesUITestSeed
        if needsLiveReload { isAwaitingInitialLiveRead = true }
        rebuildFilteredLibrary(clearCache: true)
        if needsLiveReload && !isLoading {
            Task {
                await refresh()
                isAwaitingInitialLiveRead = false
            }
        }
    }

    func restoreHeadphone(id: String) {
        guard excludedDeviceIDs.remove(id) != nil else { return }
        excludedCatalog.removeValue(forKey: id)
        persistExclusions()
        let needsLiveReload = !hasRawSamples && didRequest && !usesUITestSeed
        if needsLiveReload { isAwaitingInitialLiveRead = true }
        rebuildFilteredLibrary(clearCache: true)
        if needsLiveReload && !isLoading {
            Task {
                await refresh()
                isAwaitingInitialLiveRead = false
            }
        }
    }

    func restoreAllExcludedHeadphones() {
        guard !excludedDeviceIDs.isEmpty else { return }
        excludedDeviceIDs.removeAll()
        excludedCatalog.removeAll()
        persistExclusions()
        let needsLiveReload = !hasRawSamples && didRequest && !usesUITestSeed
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
        guard !usesUITestSeed else { return }
        let sortedIDs = excludedDeviceIDs.sorted()
        if sortedIDs.isEmpty {
            defaults.removeObject(forKey: Self.excludedIDsDefaultsKey)
            defaults.removeObject(forKey: Self.excludedCatalogDefaultsKey)
        } else {
            defaults.set(sortedIDs, forKey: Self.excludedIDsDefaultsKey)
            let prunedCatalog = excludedCatalog.filter { excludedDeviceIDs.contains($0.key) }
            excludedCatalog = prunedCatalog
            if let encoded = try? JSONEncoder().encode(prunedCatalog) {
                defaults.set(encoded, forKey: Self.excludedCatalogDefaultsKey)
            }
        }
    }

    private func resolvedExcludedHeadphones() -> [Headphones] {
        let rawByID = Dictionary(uniqueKeysWithValues: rawHeadphones.map { ($0.id, $0) })
        return excludedDeviceIDs.map { id in
            if let live = rawByID[id] { return live }
            if let cached = excludedCatalog[id] { return cached }
            return Headphones(
                id: id,
                name: id == "unknown" ? L10n.tr("common.unknown_headphone") : id,
                visualKind: id == "unknown" ? .unknown : .studioOverEar
            )
        }.sorted { lhs, rhs in
            if lhs.localizedName != rhs.localizedName {
                return lhs.localizedName.localizedStandardCompare(rhs.localizedName) == .orderedAscending
            }
            return lhs.id < rhs.id
        }
    }

    private func restoreSettingsForRecognizedHeadphones() {
        let storedIDs = excludedDeviceIDs.union(deviceOverrides.keys)
        guard !storedIDs.isEmpty else { return }
        let liveByID = Dictionary(uniqueKeysWithValues: rawHeadphones.map { ($0.id, $0) })
        var exclusionsChanged = false
        var overridesChanged = false
        for storedID in storedIDs.sorted() where liveByID[storedID] == nil {
            guard let id = HeadphoneCatalog.updatedArtworkDeviceID(for: storedID),
                  let headphone = liveByID[id] else { continue }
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
        if overridesChanged { persistIdentityOverrides() }
    }

    private func resolvedManagedHeadphones(base: [Headphones], secondsMap: [String: Double]) -> [Headphones] {
        var byID: [String: Headphones] = [:]
        for hp in resolvedExcludedHeadphones() {
            byID[hp.id] = hp
        }
        for hp in base {
            byID[hp.id] = hp
        }
        return byID.values.sorted { lhs, rhs in
            let ls = secondsMap[lhs.id] ?? 0
            let rs = secondsMap[rhs.id] ?? 0
            if ls != rs { return ls > rs }
            if lhs.localizedName != rhs.localizedName {
                return lhs.localizedName.localizedStandardCompare(rhs.localizedName) == .orderedAscending
            }
            return lhs.id < rhs.id
        }
    }

    private func rebuildFilteredLibrary(clearCache: Bool) {
        let excluded = excludedDeviceIDs
        let overrides = deviceOverrides
        let currentRawSamples = rawSamples
        let currentRawHeadphones = rawHeadphones.map { HeadphoneCatalog.applying(overrides[$0.id], to: $0) }
        let currentRawSeconds = rawDeviceSeconds
        let overriddenNames: [String: String] = {
            guard !overrides.isEmpty else { return [:] }
            var map: [String: String] = [:]
            for hp in currentRawHeadphones where overrides[hp.id] != nil {
                map[hp.id] = hp.name
            }
            return map
        }()

        // Keep persisted metadata up to date with any freshly read HealthKit device info.
        var catalogUpdated = false
        for hp in currentRawHeadphones where excluded.contains(hp.id) {
            if excludedCatalog[hp.id] != hp {
                excludedCatalog[hp.id] = hp
                catalogUpdated = true
            }
        }
        if catalogUpdated {
            persistExclusions()
        }

        let filteredHeadphones = excluded.isEmpty ? currentRawHeadphones : currentRawHeadphones.filter { !excluded.contains($0.id) }
        if selectedDevice != "all", !filteredHeadphones.contains(where: { $0.id == selectedDevice }) {
            selectedDevice = "all"
        }
        headphones = filteredHeadphones
        excludedHeadphones = resolvedExcludedHeadphones()
        managedDeviceSeconds = currentRawSeconds
        managedHeadphones = resolvedManagedHeadphones(base: currentRawHeadphones, secondsMap: currentRawSeconds)
        HardwareRenderCache.shared.prewarm(headphones: currentRawHeadphones)

        if clearCache || (currentRawSamples.isEmpty && samples.isEmpty) {
            cachedLaunch = nil
            Task.detached(priority: .utility) { LocalLaunchCache.clear() }
        }

        filterTask?.cancel()
        filterGeneration += 1
        let expectedGen = filterGeneration

        // Fast path: no exclusions or small sample set completes synchronously without spawning a task.
        if (excluded.isEmpty && overriddenNames.isEmpty) || currentRawSamples.count <= 4000 {
            isFilteringSamples = false
            let filteredSamples: [ListeningSample] = {
                if excluded.isEmpty && overriddenNames.isEmpty { return currentRawSamples }
                return currentRawSamples.compactMap { s in
                    guard !excluded.contains(s.device) else { return nil }
                    if let newName = overriddenNames[s.device], newName != s.name {
                        return ListeningSample(start: s.start, end: s.end, decibels: s.decibels, device: s.device, name: newName)
                    }
                    return s
                }
            }()
            samples = filteredSamples
            if filteredSamples.isEmpty && cachedLaunch != nil {
                cachedLaunch = nil
                Task.detached(priority: .utility) { LocalLaunchCache.clear() }
            }
            revision += 1
            return
        }

        // Large history with exclusions/overrides: filter off MainActor so toggles stay 120Hz smooth.
        isFilteringSamples = true
        filterTask = Task { [weak self] in
            let filtered = await Task.detached(priority: .userInitiated) {
                currentRawSamples.compactMap { s -> ListeningSample? in
                    guard !excluded.contains(s.device) else { return nil }
                    if let newName = overriddenNames[s.device], newName != s.name {
                        return ListeningSample(start: s.start, end: s.end, decibels: s.decibels, device: s.device, name: newName)
                    }
                    return s
                }
            }.value
            guard let self, !Task.isCancelled, self.filterGeneration == expectedGen else { return }
            self.samples = filtered
            self.isFilteringSamples = false
            if filtered.isEmpty && self.cachedLaunch != nil {
                self.cachedLaunch = nil
                Task.detached(priority: .utility) { LocalLaunchCache.clear() }
            }
            self.revision += 1
        }
    }

    func restoreSource() async {
        guard !sourceRestored else { return }
        sourceRestored = true
        defer { isAwaitingInitialLiveRead = false }
        // Clear any legacy demo preference from pre-1.0 builds so users go straight to Apple Health.
        defaults.removeObject(forKey: "prefersListeningDemo")
        #if targetEnvironment(simulator)
        if usesUITestSeed {
            isRestoringLaunchCache = false
            isAwaitingInitialLiveRead = false
            didRequest = true
            authRequestStatus = .unnecessary
            cachedLaunch = nil
            apply(.simulatorFixture(calendar: .current, now: .now))
            return
        }
        #endif
        if isRestoringLaunchCache {
            let targetRange = range
            let sortedExcluded = excludedDeviceIDs.sorted()
            let initialDay = Calendar.current.startOfDay(for: .now)
            let cal = Calendar.current
            let loaded = await Task.detached(priority: .userInitiated) { () -> CachedLaunchSnapshot? in
                guard let cached = LocalLaunchCache.load(),
                      cached.report.seconds > 0,
                      cached.isCompatible(
                          range: targetRange,
                          day: initialDay,
                          calendar: cal,
                          excludedDeviceIDs: sortedExcluded
                      ) else {
                    return nil
                }
                return cached
            }.value
            if let loaded, rawSamples.isEmpty {
                cachedLaunch = loaded
                headphones = loaded.headphones
                managedDeviceSeconds = loaded.deviceTotals
                managedHeadphones = resolvedManagedHeadphones(base: loaded.headphones, secondsMap: loaded.deviceTotals)
                lastRead = loaded.savedAt
                HardwareRenderCache.shared.prewarm(headphones: loaded.headphones)
            }
            isRestoringLaunchCache = false
        }
        await checkAuthorizationRequestStatus()
        if authRequestStatus == .unknown {
            didRequest = defaults.bool(forKey: "healthRequestShown")
        }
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
        if let status = try? await store.statusForAuthorizationRequest(toShare: [], read: [type]) {
            authRequestStatus = status
            if status == .unnecessary {
                didRequest = true
                defaults.set(true, forKey: "healthRequestShown")
            } else if status == .shouldRequest {
                didRequest = false
                stopObservingHealthChanges()
                defaults.removeObject(forKey: "healthRequestShown")
                cachedLaunch = nil
                Task.detached(priority: .utility) { LocalLaunchCache.clear() }
            }
        }
    }

    func request() async {
        guard !isLoading else { return }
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
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            didRequest = true
            authRequestStatus = .unnecessary
            defaults.set(true, forKey: "healthRequestShown")
            startObservingHealthChangesIfAuthorized()
            await load(generation: generation)
        } catch {
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            self.error = L10n.tr("error.auth_failed")
        }
    }

    func refreshWhenActive() async {
        guard sourceRestored, !usesUITestSeed else { return }
        let calendar = Calendar.current
        let now = Date.now
        if calendar != reportCalendar || !calendar.isDate(reportDate, inSameDayAs: now) {
            reportDate = now
            reportCalendar = calendar
            revision += 1
        }
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        // Bypass the 60s cooldown when recovering from a previous error, deferred unlock read, or zero-record state.
        let needsImmediateRetry = error != nil || deferredRefreshUntilUnlock || !hasRawSamples
        let minInterval: TimeInterval = needsImmediateRetry ? 1 : 60
        guard lastAttempt.map({ now.timeIntervalSince($0) >= minInterval || now < $0 }) ?? true else { return }
        deferredRefreshUntilUnlock = false
        if !hasRawSamples {
            await checkAuthorizationRequestStatus()
        }
        await refresh()
    }

    func refreshWhenProtectedDataAvailable() async {
        guard sourceRestored, didRequest, !usesUITestSeed else { return }
        guard deferredRefreshUntilUnlock || error != nil || !hasLoadedLiveLibrary else { return }
        deferredRefreshUntilUnlock = false
        await refresh()
    }

    func refresh() async {
        guard didRequest, !usesUITestSeed, !isLoading, HKHealthStore.isHealthDataAvailable() else { return }
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        let generation = sourceGeneration
        isLoading = true
        defer { if generation == sourceGeneration { isLoading = false } }
        await load(generation: generation, allowTransientRetry: true)
    }

    /// User-initiated pull-to-refresh: ensures the native refresh spinner remains clearly
    /// visible long enough to confirm the sync ran, and awaits any in-flight read instead
    /// of collapsing immediately.
    func pullToRefresh() async {
        let start = ContinuousClock.now
        if isLoading, let activeRead = healthRead {
            _ = try? await activeRead.value
        } else {
            await refresh()
        }
        let elapsed = start.duration(to: .now)
        let minVisible = Duration.milliseconds(500)
        if elapsed < minVisible {
            try? await Task.sleep(for: minVisible - elapsed)
        }
        if !Task.isCancelled {
            TactileEngine.shared.faderDetent()
        }
    }

    func startObservingHealthChangesIfAuthorized() {
        guard observerQuery == nil, didRequest, !usesUITestSeed, HKHealthStore.isHealthDataAvailable() else { return }
        let query = HKObserverQuery(sampleType: type, predicate: nil) { [weak self] _, completionHandler, error in
            completionHandler()
            guard error == nil else { return }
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
        observerQuery = query
        store.execute(query)
    }

    func stopObservingHealthChanges() {
        observerDebounceTask?.cancel()
        observerDebounceTask = nil
        if let query = observerQuery {
            store.stop(query)
            observerQuery = nil
        }
    }

    private func load(generation: Int, allowTransientRetry: Bool = true) async {
        guard UIApplication.shared.isProtectedDataAvailable else {
            deferredRefreshUntilUnlock = true
            return
        }
        if error != nil { error = nil }
        lastAttempt = .now
        let previousSamples: [ListeningSample]? = hasLoadedLiveLibrary ? rawSamples : nil
        let previousHeadphones: [Headphones]? = hasLoadedLiveLibrary ? rawHeadphones : nil
        let read = Task {
            try await ListeningLibrary.read(
                from: store,
                type: type,
                previousSamples: previousSamples,
                previousHeadphones: previousHeadphones
            )
        }
        healthRead = read
        defer { if sourceGeneration == generation { healthRead = nil } }
        do {
            let library = try await withTaskCancellationHandler {
                try await read.value
            } onCancel: {
                read.cancel()
            }
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            hasLoadedLiveLibrary = true
            deferredRefreshUntilUnlock = false
            if let library {
                apply(library)
            } else {
                lastRead = .now
            }
            lastAttempt = .now
        } catch is CancellationError {
            return
        } catch let hkError as HKError {
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            if hkError.code == .errorNoData {
                hasLoadedLiveLibrary = true
                deferredRefreshUntilUnlock = false
                apply(ListeningLibrary(samples: []))
                lastAttempt = .now
                return
            }
            if hkError.code == .errorDatabaseInaccessible {
                if !UIApplication.shared.isProtectedDataAvailable {
                    deferredRefreshUntilUnlock = true
                    return
                }
                if allowTransientRetry {
                    try? await Task.sleep(for: .milliseconds(700))
                    guard generation == sourceGeneration, !Task.isCancelled else { return }
                    await load(generation: generation, allowTransientRetry: false)
                    return
                }
            }
            self.error = L10n.tr("error.read_locked")
        } catch {
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            self.error = L10n.tr("error.read_locked")
        }
    }

    private func apply(_ library: ListeningLibrary) {
        rawSamples = library.samples
        hasRawSamples = !library.samples.isEmpty
        rawHeadphones = library.headphones
        rawDeviceSeconds = library.deviceSeconds
        totalSampleCount = library.samples.count
        earliestSampleDate = library.earliestSampleDate
        latestSampleDate = library.latestSampleDate
        reportDate = .now
        reportCalendar = .current
        lastRead = reportDate
        restoreSettingsForRecognizedHeadphones()
        rebuildFilteredLibrary(clearCache: false)
    }
}

private struct ListeningLibrary: Sendable {
    let samples: [ListeningSample]
    let headphones: [Headphones]
    let deviceSeconds: [String: Double]
    let earliestSampleDate: Date?
    let latestSampleDate: Date?

    init(samples: [ListeningSample], catalog: [String: Headphones] = [:]) {
        self.samples = samples
        var latest: [String: (date: Date, headphones: Headphones)] = [:]
        var intervalsByDevice: [String: [(Date, Date)]] = [:]
        var minStart: Date?
        var maxEnd: Date?
        for sample in samples {
            if let curMin = minStart {
                if sample.start < curMin { minStart = sample.start }
            } else {
                minStart = sample.start
            }
            if let curMax = maxEnd {
                if sample.end > curMax { maxEnd = sample.end }
            } else {
                maxEnd = sample.end
            }
            intervalsByDevice[sample.device, default: []].append((sample.start, sample.end))
            if let previous = latest[sample.device], !(previous.date < sample.end) { continue }
            let resolved = catalog[sample.device]
                ?? Headphones(id: sample.device, name: sample.name, visualKind: sample.device == "unknown" ? .unknown : .studioOverEar)
            latest[sample.device] = (sample.end, resolved)
        }
        self.earliestSampleDate = minStart
        self.latestSampleDate = maxEnd
        var totals: [String: Double] = [:]
        totals.reserveCapacity(intervalsByDevice.count)
        for (deviceID, spans) in intervalsByDevice {
            var isSorted = true
            if spans.count > 1 {
                for i in 1..<spans.count where spans[i].0 < spans[i - 1].0 {
                    isSorted = false
                    break
                }
            }
            let sorted = isSorted ? spans : spans.sorted { $0.0 < $1.0 }
            var total = 0.0
            var curStart: Date?
            var curEnd: Date?
            for (s, e) in sorted {
                guard e > s else { continue }
                if let cs = curStart, let ce = curEnd {
                    if s <= ce {
                        if e > ce { curEnd = e }
                    } else {
                        total += ce.timeIntervalSince(cs)
                        curStart = s
                        curEnd = e
                    }
                } else {
                    curStart = s
                    curEnd = e
                }
            }
            if let cs = curStart, let ce = curEnd {
                total += ce.timeIntervalSince(cs)
            }
            totals[deviceID] = total
        }
        deviceSeconds = totals
        headphones = latest.values.sorted { first, second in
            if first.date != second.date { return first.date > second.date }
            return first.headphones.id < second.headphones.id
        }.map(\.headphones)
    }

    @concurrent static func read(from store: HKHealthStore, type: HKQuantityType,
                                 previousSamples: [ListeningSample]?,
                                 previousHeadphones: [Headphones]?) async throws -> Self? {
        let predicate = HKQuery.predicateForSamples(withStart: nil, end: .now, options: .strictEndDate)
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let rows = try await query.result(for: store)
        try Task.checkCancellation()
        let unit = HKUnit.decibelAWeightedSoundPressureLevel()
        var samples: [ListeningSample] = []
        samples.reserveCapacity(rows.count)
        var knownDevices: [HKDevice: Headphones] = [:]
        var knownMetadataDevices: [String: Headphones?] = [:]
        var catalog: [String: Headphones] = [:]
        let unknown = Headphones(
            id: "unknown",
            name: L10n.tr("common.unknown_headphone"),
            modelLabel: L10n.tr("common.unknown_model_sub"),
            visualKind: .unknown
        )
        catalog[unknown.id] = unknown

        for row in rows {
            try Task.checkCancellation()
            let decibels = row.quantity.doubleValue(for: unit)
            let preCheck = ListeningSample(start: row.startDate, end: row.endDate,
                                           decibels: decibels, device: "", name: "")
            guard ListeningReport.isValid(preCheck) else { continue }

            let headphones: Headphones
            if let device = row.device {
                if let known = knownDevices[device] {
                    headphones = known
                } else {
                    headphones = identify(device, metadata: row.metadata) ?? unknown
                    knownDevices[device] = headphones
                }
            } else if let metadata = row.metadata {
                let metaName = metadata[HKMetadataKeyDeviceName] as? String
                let metaMaker = metadata[HKMetadataKeyDeviceManufacturerName] as? String
                if (metaName?.isEmpty == false) || (metaMaker?.isEmpty == false) {
                    let metaKey = "\(metaName ?? "")\u{1F}\(metaMaker ?? "")"
                    if let cached = knownMetadataDevices[metaKey] {
                        headphones = cached ?? unknown
                    } else {
                        let resolved = identifyFromMetadata(metadata)
                        knownMetadataDevices[metaKey] = resolved
                        headphones = resolved ?? unknown
                    }
                } else {
                    headphones = unknown
                }
            } else {
                headphones = unknown
            }
            // Keep the richest/latest metadata (e.g. latest firmwareVersion) for each canonical valid device ID.
            if let existing = catalog[headphones.id] {
                catalog[headphones.id] = Headphones(
                    id: existing.id,
                    name: existing.name,
                    modelLabel: headphones.modelLabel ?? existing.modelLabel,
                    generationKey: headphones.generationKey ?? existing.generationKey,
                    modelCode: headphones.modelCode ?? existing.modelCode,
                    bluetoothPID: headphones.bluetoothPID ?? existing.bluetoothPID,
                    manufacturer: headphones.manufacturer ?? existing.manufacturer,
                    hardwareVersion: headphones.hardwareVersion ?? existing.hardwareVersion,
                    firmwareVersion: headphones.firmwareVersion ?? existing.firmwareVersion,
                    visualKind: existing.visualKind == .unknown ? headphones.visualKind : existing.visualKind,
                    customAssetName: headphones.customAssetName ?? existing.customAssetName
                )
            } else {
                catalog[headphones.id] = headphones
            }
            samples.append(ListeningSample(start: row.startDate, end: row.endDate,
                                           decibels: decibels,
                                           device: headphones.id, name: headphones.name))
        }
        let built = Self(samples: samples, catalog: catalog)
        if let previousSamples, let previousHeadphones,
           built.samples == previousSamples && built.headphones == previousHeadphones {
            return nil
        }
        return built
    }

    private static func identify(_ device: HKDevice, metadata: [String: Any]? = nil) -> Headphones? {
        let metaName = (metadata?[HKMetadataKeyDeviceName] as? String)
        let metaMaker = (metadata?[HKMetadataKeyDeviceManufacturerName] as? String)
        return HeadphoneCatalog.resolve(
            name: (device.name?.isEmpty == false ? device.name : metaName),
            manufacturer: (device.manufacturer?.isEmpty == false ? device.manufacturer : metaMaker),
            model: device.model,
            hardwareVersion: device.hardwareVersion,
            firmwareVersion: device.firmwareVersion,
            localIdentifier: device.localIdentifier
        )
    }

    private static func identifyFromMetadata(_ metadata: [String: Any]?) -> Headphones? {
        guard let metadata else { return nil }
        let metaName = metadata[HKMetadataKeyDeviceName] as? String
        let metaMaker = metadata[HKMetadataKeyDeviceManufacturerName] as? String
        guard (metaName?.isEmpty == false) || (metaMaker?.isEmpty == false) else { return nil }
        return HeadphoneCatalog.resolve(
            name: metaName,
            manufacturer: metaMaker,
            model: nil,
            hardwareVersion: nil
        )
    }

    #if targetEnvironment(simulator)
    static func simulatorFixture(calendar: Calendar, now: Date) -> Self {
        let base = calendar.startOfDay(for: now)
        let pro2 = HeadphoneCatalog.resolve(
            name: "AirPods Pro", manufacturer: "Apple Inc.",
            model: "A3048", hardwareVersion: "Device1,8228", firmwareVersion: "7B21"
        )!
        let pro1 = HeadphoneCatalog.resolve(
            name: "AirPods Pro", manufacturer: "Apple Inc.",
            model: "A2084", hardwareVersion: "iProd8,1", firmwareVersion: "6A326"
        )!
        let maxUSBC = HeadphoneCatalog.resolve(
            name: "AirPods Max", manufacturer: "Apple Inc.",
            model: "A3184", hardwareVersion: "Device1,8223", firmwareVersion: "7A302"
        )!
        let airPods4 = HeadphoneCatalog.resolve(
            name: "AirPods 4", manufacturer: "Apple Inc.",
            model: "A3053", hardwareVersion: "Device1,8217", firmwareVersion: "7B19"
        )!

        var examples: [ListeningSample] = []
        for offset in 0..<760 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: base),
                  let day = calendar.ordinality(of: .day, in: .era, for: date) else { continue }
            guard day % 9 != 0, (day / 31 + day % 5) % 6 != 0 else { continue }
            let weekday = calendar.component(.weekday, from: date)
            let weekend = weekday == 1 || weekday == 7
            let startHours = weekend ? [10, 15, 20] : [7, 12, 17]
            for (slot, hour) in startHours.enumerated() {
                if slot == 1, day % 3 != 0 { continue }
                if slot == 2, day % 4 == 0 { continue }
                let variation = (day * 47 + slot * 61) % 103
                let minute = hour * 60 + variation
                guard let start = calendar.date(bySettingHour: minute / 60, minute: minute % 60,
                                                second: 0, of: date), start < now else { continue }
                let atHome = weekend ? slot != 1 : slot == 1 || day % 6 == 0
                let chosen: Headphones
                if atHome {
                    chosen = maxUSBC
                } else if offset > 460 {
                    chosen = pro1
                } else {
                    chosen = pro2
                }
                let length = atHome ? 40 + variation % 82 : 12 + variation % 26
                let end = min(now, start.addingTimeInterval(Double(length) * 60))
                let typicalLevel = atHome ? 56 + variation % 18 : (chosen.id == pro1.id ? 66 + variation % 17 : 63 + variation % 19)
                let level = day % 17 == 0 && slot == 2 ? 88 + variation % 5 : typicalLevel
                examples.append(ListeningSample(start: start, end: end, decibels: Double(level),
                                                device: chosen.id, name: chosen.name))
                // Short secondary commute clip for AirPods Pro 2 so its session count leads while Max leads total hours
                if chosen.id == pro2.id && slot == 0 && day % 2 == 0 {
                    let s2 = start.addingTimeInterval(Double(length + 12) * 60)
                    let e2 = min(now, s2.addingTimeInterval(Double(8 + variation % 10) * 60))
                    if s2 < e2 {
                        examples.append(ListeningSample(start: s2, end: e2, decibels: Double(64 + variation % 12),
                                                        device: pro2.id, name: pro2.name))
                    }
                }
            }
        }
        // Ensure simulator UI tests & App Store screenshots always have realistic Today sessions even right after midnight
        let hasTodaySample = examples.contains { calendar.isDate($0.start, inSameDayAs: base) }
        if !hasTodaySample {
            let todaySlots: [(Int, Int, Int, Double, Headphones)] = [
                (8, 15, 42, 66, pro2),
                (12, 25, 54, 62, maxUSBC),
                (15, 40, 68, 59, maxUSBC),
                (18, 20, 38, 68, pro2),
                (21, 5, 64, 57, maxUSBC),
            ]
            for (h, m, mins, db, dev) in todaySlots {
                if let s = calendar.date(bySettingHour: h, minute: m, second: 0, of: base) {
                    let e = s.addingTimeInterval(Double(mins) * 60)
                    examples.append(ListeningSample(start: s, end: e, decibels: db, device: dev.id, name: dev.name))
                }
            }
        }

        // Sparse usage (<1% share) for AirPods 4 so UI tests explicitly verify "<1%" rendering
        for rareOffset in [6, 19, 44] {
            if let d = calendar.date(byAdding: .day, value: -rareOffset, to: base),
               let s = calendar.date(bySettingHour: 16, minute: 10, second: 0, of: d) {
                let e = min(now, s.addingTimeInterval(7 * 60))
                if s < e {
                    examples.append(ListeningSample(start: s, end: e, decibels: 65,
                                                    device: airPods4.id, name: airPods4.name))
                }
            }
        }
        var catalog: [String: Headphones] = [pro2.id: pro2, pro1.id: pro1, maxUSBC.id: maxUSBC, airPods4.id: airPods4]

        // Optional 14-headphone stress fixture for verifying dense multi-device layouts on iPad & iPhone
        if ProcessInfo.processInfo.arguments.contains("-ResonanceManyDevices") {
            let extraSpecs: [(String, String, String, Int, Int)] = [
                ("AirPods 4 (ANC)", "Apple Inc.", "A3056", 48, 42),
                ("AirPods (第 3 代)", "Apple Inc.", "A2564", 39, 36),
                ("AirPods (第 2 代)", "Apple Inc.", "A2032", 31, 30),
                ("Beats Studio Pro", "Beats", "A2924", 27, 45),
                ("Beats Fit Pro", "Beats", "A2576", 22, 28),
                ("Powerbeats Pro 2", "Beats", "A3157", 18, 34),
                ("WH-1000XM5", "Sony", "YY2954", 15, 40),
                ("Bose QC Ultra", "Bose", "440108", 12, 32),
                ("MOMENTUM 4", "Sennheiser", "M4AEBT", 9, 25),
                ("EarPods (USB-C)", "Apple Inc.", "A3046", 5, 18),
            ]
            for (idx, spec) in extraSpecs.enumerated() {
                guard let hp = HeadphoneCatalog.resolve(
                    name: spec.0, manufacturer: spec.1, model: spec.2, hardwareVersion: nil, firmwareVersion: nil
                ) else { continue }
                catalog[hp.id] = hp
                for k in 0..<spec.3 {
                    let dayOffset = 3 + k * 7 + (idx * 3) % 5
                    if let d = calendar.date(byAdding: .day, value: -dayOffset, to: base),
                       let s = calendar.date(bySettingHour: (9 + idx + k) % 14 + 8, minute: (idx * 13 + k * 7) % 55, second: 0, of: d) {
                        let e = min(now, s.addingTimeInterval(Double(spec.4 + (k % 15)) * 60))
                        if s < e {
                            examples.append(ListeningSample(start: s, end: e, decibels: Double(64 + (idx + k) % 14),
                                                            device: hp.id, name: hp.name))
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.arguments.contains("-ResonanceUITestTodayOnlyProfile") {
            examples.removeAll { $0.device == pro2.id }
            if let start = calendar.date(bySettingHour: 8, minute: 15, second: 0, of: base) {
                examples.append(ListeningSample(start: start, end: start.addingTimeInterval(42 * 60),
                                                decibels: 66, device: pro2.id, name: pro2.name))
            }
        }

        return Self(samples: examples, catalog: catalog)
    }
    #endif
}
