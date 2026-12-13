import Foundation

struct CachedTodayDetail: Codable, Sendable {
    let sessions: Int
    let hourlySeconds: [Double]
    let topDeviceName: String?
    let breakdown: ListeningDayBreakdown?
    var recentPace: TodayPaceComparison? = nil
}

struct CachedLaunchSnapshot: Codable, Sendable {
    static let currentSchemaVersion = 14
    let schemaVersion, rangeRawValue: Int
    let dayTimestamp: TimeInterval
    let timeZoneIdentifier, calendarIdentifier: String
    let excludedDeviceIDs: [String]
    let report: ListeningReport
    let headphones: [Headphones]
    let deviceTotals: [String: Double]
    let todayDetail: CachedTodayDetail?
    let savedAt: Date

    func isCompatible(range: ListeningRange, day: Date, calendar: Calendar, excludedDeviceIDs: [String]) -> Bool {
        schemaVersion == Self.currentSchemaVersion && rangeRawValue == range.rawValue
            && timeZoneIdentifier == calendar.timeZone.identifier
            && calendarIdentifier == String(describing: calendar.identifier)
            && self.excludedDeviceIDs == excludedDeviceIDs
            && calendar.isDate(Date(timeIntervalSince1970: dayTimestamp), inSameDayAs: day)
    }
}

/// One queue orders refreshes, preference changes and subsequent reads across windows.
final class LocalLaunchCache: Sendable {
    static let shared = LocalLaunchCache(directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first)
    private let queue = DispatchQueue(label: "app.fawen.resonance.launch-cache", qos: .utility)
    private let directory: URL?

    init(directory: URL?) { self.directory = directory }

    private func url(version: Int) -> URL? {
        directory?.appendingPathComponent("resonance_launch_snapshot_v\(version).json")
    }

    private func removeLegacy() {
        for version in 1..<CachedLaunchSnapshot.currentSchemaVersion {
            if let old = url(version: version) { try? FileManager.default.removeItem(at: old) }
        }
    }

    func load() -> CachedLaunchSnapshot? {
        queue.sync {
            guard let file = url(version: CachedLaunchSnapshot.currentSchemaVersion),
                  let data = try? Data(contentsOf: file),
                  let decoded = try? JSONDecoder().decode(CachedLaunchSnapshot.self, from: data),
                  decoded.schemaVersion == CachedLaunchSnapshot.currentSchemaVersion else { return nil }
            return decoded
        }
    }

    func replace(with snapshot: CachedLaunchSnapshot?) {
        queue.async { [self] in
            removeLegacy()
            guard var file = url(version: CachedLaunchSnapshot.currentSchemaVersion) else { return }
            guard let snapshot, snapshot.report.hasListeningData else {
                try? FileManager.default.removeItem(at: file)
                return
            }
            do {
                let data = try JSONEncoder().encode(snapshot)
                #if os(macOS)
                // Standalone tests use a temporary directory outside the iOS data protection domain.
                try data.write(to: file, options: .atomic)
                #else
                try data.write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
                #endif
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try? file.setResourceValues(values)
            } catch {
                // A failed replacement must not leave an older reading eligible for display.
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
}
