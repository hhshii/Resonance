import Foundation
import HealthKit
import Combine

struct CachedLaunchSnapshot: Codable, Sendable {
    static let currentSchemaVersion = 3

    let schemaVersion: Int
    let rangeRawValue: Int
    let dayTimestamp: TimeInterval
    let timeZoneIdentifier: String
    let calendarIdentifier: String
    let report: ListeningReport
    let headphones: [Headphones]
    let deviceTotals: [String: Double]
    let savedAt: Date

    func isCompatible(range: ListeningRange, day: Date, calendar: Calendar) -> Bool {
        guard schemaVersion == Self.currentSchemaVersion else { return false }
        guard rangeRawValue == range.rawValue else { return false }
        guard timeZoneIdentifier == calendar.timeZone.identifier else { return false }
        guard calendarIdentifier == String(describing: calendar.identifier) else { return false }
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

    private static var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("resonance_launch_snapshot_v3.json")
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
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

@MainActor final class ListeningStore: ObservableObject {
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

    #if targetEnvironment(simulator)
    private let usesUITestSeed = ProcessInfo.processInfo.arguments.contains("-ResonanceUITestSeed")
    #else
    private let usesUITestSeed = false
    #endif

    @Published private(set) var samples: [ListeningSample] = []
    @Published private(set) var headphones: [Headphones] = []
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

    var hasDisplayableData: Bool {
        !samples.isEmpty || cachedLaunch != nil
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
        let initialDay = Calendar.current.startOfDay(for: .now)
        if requested && !usesUITestSeed,
           let cached = LocalLaunchCache.load(),
           cached.report.seconds > 0,
           cached.isCompatible(range: range, day: initialDay, calendar: .current) {
            cachedLaunch = cached
            headphones = cached.headphones
            lastRead = cached.savedAt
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
        let previousSamples: [ListeningSample]? = hasLoadedLiveLibrary ? samples : nil
        let previousHeadphones: [Headphones]? = hasLoadedLiveLibrary ? headphones : nil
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
        if selectedDevice != "all", !library.headphones.contains(where: { $0.id == selectedDevice }) {
            selectedDevice = "all"
        }
        samples = library.samples
        headphones = library.headphones
        if library.samples.isEmpty {
            cachedLaunch = nil
            Task.detached(priority: .utility) { LocalLaunchCache.clear() }
        }
        reportDate = .now
        reportCalendar = .current
        lastRead = reportDate
        revision += 1
    }
}

private struct ListeningLibrary: Sendable {
    let samples: [ListeningSample]
    let headphones: [Headphones]

    init(samples: [ListeningSample], catalog: [String: Headphones] = [:]) {
        self.samples = samples
        var latest: [String: (date: Date, headphones: Headphones)] = [:]
        for sample in samples {
            if let previous = latest[sample.device], !(previous.date < sample.end) { continue }
            let resolved = catalog[sample.device]
                ?? Headphones(id: sample.device, name: sample.name, visualKind: sample.device == "unknown" ? .unknown : .studioOverEar)
            latest[sample.device] = (sample.end, resolved)
        }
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
