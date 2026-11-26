import Foundation
import HealthKit
import Combine

struct CachedLaunchSnapshot: Codable, Sendable {
    static let currentSchemaVersion = 4

    let schemaVersion: Int
    let rangeRawValue: Int
    let dayTimestamp: TimeInterval
    let timeZoneIdentifier: String
    let calendarIdentifier: String
    let excludedDeviceIDs: [String]
    let report: ListeningReport
    let headphones: [Headphones]
    let deviceTotals: [String: Double]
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
    private static var legacyV1URL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v1.json")
    }

    private static var legacyV2URL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v2.json")
    }

    private static var legacyV3URL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v3.json")
    }

    private static var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v4.json")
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
        if let legacy = legacyV1URL { try? FileManager.default.removeItem(at: legacy) }
        if let legacy2 = legacyV2URL { try? FileManager.default.removeItem(at: legacy2) }
        if let legacy3 = legacyV3URL { try? FileManager.default.removeItem(at: legacy3) }
        guard let url = fileURL, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(resourceValues)
    }

    static func clear() {
        if let legacy = legacyV1URL { try? FileManager.default.removeItem(at: legacy) }
        if let legacy2 = legacyV2URL { try? FileManager.default.removeItem(at: legacy2) }
        if let legacy3 = legacyV3URL { try? FileManager.default.removeItem(at: legacy3) }
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

@MainActor final class ListeningStore: ObservableObject {
    private static let excludedIDsDefaultsKey = "excludedHeadphoneIDs"
    private static let excludedCatalogDefaultsKey = "excludedHeadphoneCatalog"

    private let store = HKHealthStore()
    private let type = HKQuantityType(.headphoneAudioExposure)
    private let defaults = UserDefaults.standard
    private var sourceRestored = false
    private var hasLoadedLiveLibrary = false
    private var sourceGeneration = 0
    private var healthRead: Task<ListeningLibrary?, Error>?
    private var lastAttempt: Date?
    private var reportCalendar = Calendar.current
    private var reportDate = Date.now
    private var rawSamples: [ListeningSample] = []
    private var rawHeadphones: [Headphones] = []
    private var rawDeviceSeconds: [String: Double] = [:]
    private var excludedCatalog: [String: Headphones] = [:]

    #if targetEnvironment(simulator)
    private let usesUITestSeed = ProcessInfo.processInfo.arguments.contains("-ResonanceUITestSeed")
    #else
    private let usesUITestSeed = false
    #endif

    @Published private(set) var samples: [ListeningSample] = []
    @Published private(set) var headphones: [Headphones] = []
    @Published private(set) var managedHeadphones: [Headphones] = []
    @Published private(set) var managedDeviceSeconds: [String: Double] = [:]
    @Published private(set) var excludedDeviceIDs: Set<String> = []
    @Published private(set) var excludedHeadphones: [Headphones] = []
    @Published private(set) var cachedLaunch: CachedLaunchSnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var error: String?
    @Published private(set) var lastRead: Date?
    @Published private(set) var didRequest = false
    @Published private(set) var authRequestStatus: HKAuthorizationRequestStatus = .unknown
    @Published var range: ListeningRange = .all
    @Published private(set) var revision = 0
    @Published var selectedDevice = "all"

    var healthAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    var allHeadphonesExcluded: Bool {
        !rawSamples.isEmpty && samples.isEmpty && !excludedDeviceIDs.isEmpty
    }

    var hasDisplayableData: Bool {
        !rawSamples.isEmpty || !samples.isEmpty || cachedLaunch != nil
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
            excludedHeadphones = resolvedExcludedHeadphones()
        }
        let initialDay = Calendar.current.startOfDay(for: .now)
        if requested && !usesUITestSeed,
           let cached = LocalLaunchCache.load(),
           cached.report.seconds > 0,
           cached.isCompatible(
               range: range,
               day: initialDay,
               calendar: .current,
               excludedDeviceIDs: excludedDeviceIDs.sorted()
           ) {
            cachedLaunch = cached
            headphones = cached.headphones
            managedDeviceSeconds = cached.deviceTotals
            managedHeadphones = resolvedManagedHeadphones(base: cached.headphones, secondsMap: cached.deviceTotals)
            lastRead = cached.savedAt
        } else {
            managedHeadphones = excludedHeadphones
        }
    }

    func persistLaunchCache(
        report: ListeningReport,
        deviceTotals: [String: Double],
        headphones: [Headphones],
        range: ListeningRange,
        day: Date,
        calendar: Calendar
    ) {
        guard !usesUITestSeed, range != .custom, report.seconds > 0 else { return }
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
            savedAt: .now
        )
        cachedLaunch = snapshot
        Task.detached(priority: .utility) {
            LocalLaunchCache.save(snapshot)
        }
    }

    func isHeadphoneExcluded(_ id: String) -> Bool {
        excludedDeviceIDs.contains(id)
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
        rebuildFilteredLibrary(clearCache: true)
        if rawSamples.isEmpty && didRequest && !usesUITestSeed && !isLoading {
            Task { await refresh() }
        }
    }

    func restoreHeadphone(id: String) {
        guard excludedDeviceIDs.remove(id) != nil else { return }
        excludedCatalog.removeValue(forKey: id)
        persistExclusions()
        rebuildFilteredLibrary(clearCache: true)
        if rawSamples.isEmpty && didRequest && !usesUITestSeed && !isLoading {
            Task { await refresh() }
        }
    }

    func restoreAllExcludedHeadphones() {
        guard !excludedDeviceIDs.isEmpty else { return }
        excludedDeviceIDs.removeAll()
        excludedCatalog.removeAll()
        persistExclusions()
        rebuildFilteredLibrary(clearCache: true)
        if rawSamples.isEmpty && didRequest && !usesUITestSeed && !isLoading {
            Task { await refresh() }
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
        let filteredSamples = excluded.isEmpty ? rawSamples : rawSamples.filter { !excluded.contains($0.device) }
        let filteredHeadphones = excluded.isEmpty ? rawHeadphones : rawHeadphones.filter { !excluded.contains($0.id) }

        // Keep persisted metadata up to date with any freshly read HealthKit device info.
        var catalogUpdated = false
        for hp in rawHeadphones where excluded.contains(hp.id) {
            if excludedCatalog[hp.id] != hp {
                excludedCatalog[hp.id] = hp
                catalogUpdated = true
            }
        }
        if catalogUpdated {
            persistExclusions()
        }

        if selectedDevice != "all", !filteredHeadphones.contains(where: { $0.id == selectedDevice }) {
            selectedDevice = "all"
        }
        samples = filteredSamples
        headphones = filteredHeadphones
        excludedHeadphones = resolvedExcludedHeadphones()
        managedDeviceSeconds = rawDeviceSeconds
        managedHeadphones = resolvedManagedHeadphones(base: rawHeadphones, secondsMap: rawDeviceSeconds)
        if clearCache || filteredSamples.isEmpty {
            cachedLaunch = nil
            Task.detached(priority: .utility) { LocalLaunchCache.clear() }
        }
        revision += 1
    }

    func restoreSource() async {
        guard !sourceRestored else { return }
        sourceRestored = true
        // Clear any legacy demo preference from pre-1.0 builds so users go straight to Apple Health.
        defaults.removeObject(forKey: "prefersListeningDemo")
        #if targetEnvironment(simulator)
        if usesUITestSeed {
            didRequest = true
            authRequestStatus = .unnecessary
            cachedLaunch = nil
            apply(.simulatorFixture(calendar: .current, now: .now))
            return
        }
        #endif
        await checkAuthorizationRequestStatus()
        didRequest = defaults.bool(forKey: "healthRequestShown") || authRequestStatus == .unnecessary
        if didRequest {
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
        guard lastAttempt.map({ now.timeIntervalSince($0) >= 60 || now < $0 }) ?? true else { return }
        await refresh()
    }

    func refresh() async {
        guard didRequest, !usesUITestSeed, !isLoading, HKHealthStore.isHealthDataAvailable() else { return }
        let generation = sourceGeneration
        isLoading = true
        defer { if generation == sourceGeneration { isLoading = false } }
        await load(generation: generation)
    }

    private func load(generation: Int) async {
        error = nil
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
            if let library {
                apply(library)
            } else {
                lastRead = .now
            }
            lastAttempt = .now
        } catch {
            guard generation == sourceGeneration, !Task.isCancelled else { return }
            self.error = L10n.tr("error.read_locked")
        }
    }

    private func apply(_ library: ListeningLibrary) {
        rawSamples = library.samples
        rawHeadphones = library.headphones
        rawDeviceSeconds = library.deviceSeconds
        reportDate = .now
        reportCalendar = .current
        lastRead = reportDate
        rebuildFilteredLibrary(clearCache: false)
    }
}

private struct ListeningLibrary: Sendable {
    let samples: [ListeningSample]
    let headphones: [Headphones]
    let deviceSeconds: [String: Double]

    init(samples: [ListeningSample], catalog: [String: Headphones] = [:]) {
        self.samples = samples
        var latest: [String: (date: Date, headphones: Headphones)] = [:]
        var intervalsByDevice: [String: [(Date, Date)]] = [:]
        for sample in samples {
            intervalsByDevice[sample.device, default: []].append((sample.start, sample.end))
            if let previous = latest[sample.device], !(previous.date < sample.end) { continue }
            let resolved = catalog[sample.device]
                ?? Headphones(id: sample.device, name: sample.name, visualKind: sample.device == "unknown" ? .unknown : .studioOverEar)
            latest[sample.device] = (sample.end, resolved)
        }
        var totals: [String: Double] = [:]
        totals.reserveCapacity(intervalsByDevice.count)
        for (deviceID, spans) in intervalsByDevice {
            let sorted = spans.sorted { $0.0 < $1.0 }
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
                    headphones = identify(device) ?? unknown
                    knownDevices[device] = headphones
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
                    visualKind: existing.visualKind == .unknown ? headphones.visualKind : existing.visualKind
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

    private static func identify(_ device: HKDevice) -> Headphones? {
        HeadphoneCatalog.resolve(
            name: device.name,
            manufacturer: device.manufacturer,
            model: device.model,
            hardwareVersion: device.hardwareVersion,
            firmwareVersion: device.firmwareVersion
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

        return Self(samples: examples, catalog: catalog)
    }
    #endif
}
